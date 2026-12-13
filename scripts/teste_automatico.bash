#!/bin/bash
set -e
trap 'echo -e "\n${RED}==>${NC} $(basename "$0") failed.\n"' ERR

# Set environment variables exports:
echo ""
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "Script de Testes Automatizados"
printf "        +-----------------------------------+\n"
echo ""
#printf "        +-----------------------------------+\n"
#printf "        |  %-33s|\n" "Testes Operacionais"
#printf "        +-----------------------------------+\n"
#printf "        |  %-33s|\n" "Testes de Resolucao"
#printf "        +-----------------------------------+\n"
#printf "        |  %-33s|\n" "Testes de Debug"
#printf "        +-----------------------------------+\n"
#printf "        |  %-33s|\n" "Testes de Reprodutibilidade"
#printf "        +-----------------------------------+\n"
#printf "        |  %-33s|\n" "Testes de Compiladores"
#printf "        +-----------------------------------+\n"
#printf "        |  %-33s|\n" "Testes Simples"
#printf "        +-----------------------------------+\n"
#printf "        |  %-33s|\n" "Teste GERAR_P1"
#printf "        +-----------------------------------+\n"
echo ""
echo "======================================================================"
. setenv.bash

# Standard directories variables:---------------------------------------
DIRHOMES=${DIR_SCRIPTS}/scripts_CD-CT; mkdir -p ${DIRHOMES}
DIRHOMED=${DIR_DADOS}/scripts_CD-CT;   mkdir -p ${DIRHOMED}
SCRIPTS=${DIRHOMES}/scripts;           mkdir -p ${SCRIPTS}
DATAIN=${DIRHOMED}/datain;             mkdir -p ${DATAIN}
DATAOUT=${DIRHOMED}/dataout;           mkdir -p ${DATAOUT}
SOURCES=${DIRHOMES}/sources;           mkdir -p ${SOURCES}
EXECS=${DIRHOMED}/execs;               mkdir -p ${EXECS}
#----------------------------------------------------------------------

# Input variables:-----------------------------------------------------
github_link="https://github.com/monanadmin/MONAN-Model.git"
monan_branch=1.4.6
convertmpas_branch=1.2.0
EXP=GFS
RES_10KM=5898242
RES_120KM=40962
RES_60KM=163842
RES_30KM=655362
RES_24KM=1024002
DATE_00Z=2026080100
DATE_12Z=2026080112
GERAR_P1_FCST=264 # Use 264 para a previsao completa de 11 dias.

#node=12
#$(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
#chmod 755 stools/setenv_PBS_ian_intel.bash
#----------------------------------------------------------------------

#suit test
RUN_OPERATIONAL=false
RUN_RESOLUTION=false
RUN_DEBUG=false
RUN_COMPILERS=false
RUN_REPRODUCIBILITY=false
RUN_SIMPLE=false
RUN_GERAR_P1=true 

echo "======================================================================"
echo ""
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "LISTANDO TESTES ATIVOS"
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "OPERACIONAL - "${RUN_OPERATIONAL}
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "RESOLUCAO - "${RUN_RESOLUTION}
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "DEBUG - "${RUN_DEBUG}
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "REPRODUTIBILIDADE - "${RUN_REPRODUCIBILITY}
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "COMPILADORES - "${RUN_COMPILERS}
printf "        +-----------------------------------+\n"
printf "        |  %-33s|\n" "GERAR_P1 - "${RUN_GERAR_P1}
printf "        +-----------------------------------+\n"
echo ""
echo ""
echo "======================================================================"
echo ""
echo "github_link - "${github_link}
echo "monan_branch - "${monan_branch}
echo ""
echo ""
read -p "Check information above, press Y to continue [Y/n]" confirma
confirma=${confirma:-Y}

if [[ ! "${confirma}" =~ ^[Yy]$ ]]
then
   echo ""
   echo -e "${RED}==>${NC} You pressed other key, Exiting......."
   echo ""
   exit
else 
    echo -e "${GREEN}==>${NC}  Tests, github and branch are OK"
fi


# Datas iniciais fixas do GERAR_P1.
GERAR_P1_DATES=(
    2024042000
    2024042100
    2024042200
    2024042300
    2024042400
    2024042500
    2024042600
    2024042700
    2024042800
    2024042900
    2024043000
    2024050100
)

TEST_REPORT=${DATAOUT}/relatorio_testes.txt
declare -A TEST_STATUS
ACTIVE_TEST=""

mark_test_ok() {
    TEST_STATUS[${ACTIVE_TEST}]=OK
    ACTIVE_TEST=""
}

test_group_status() {
    local enabled="$1"
    shift
    local test

    [[ "${enabled}" == true ]] || { echo "SKIPPED"; return; }
    for test in "$@"; do
        [[ "${TEST_STATUS[${test}]:-NOT RUN}" != ERROR ]] || { echo "ERROR"; return; }
    done
    for test in "$@"; do
        [[ "${TEST_STATUS[${test}]:-NOT RUN}" == OK ]] || { echo "NOT RUN"; return; }
    done
    echo "OK"
}

test_case_status() {
    local test="$1"
    local enabled="$2"
    [[ "${enabled}" == true ]] || { echo "SKIPPED"; return; }
    echo "${TEST_STATUS[${test}]:-NOT RUN}"
}

report_border() {
    printf '+%*s+\n' 69 '' | tr ' ' '-'
}

report_line() {
    printf '| %-67s |\n' "$1"
}

report_status_line() {
    printf '| %-58s %-8s |\n' "$1" "$2"
}

report_group() {
    local title="$1"
    local enabled="$2"
    shift 2
    local keys=() labels=() test index status

    while (($#)); do
        keys+=("$1")
        labels+=("$2")
        shift 2
    done

    status=$(test_group_status "${enabled}" "${keys[@]}")
    report_status_line "${title}" "${status}"
    if [[ "${enabled}" == true ]]; then
        for index in "${!keys[@]}"; do
            report_status_line "${labels[${index}]}" "$(test_case_status "${keys[${index}]}" true)"
        done
    fi
    report_line ""
}

write_final_report() {
    local exit_code=$?

    trap - EXIT
    if [[ -n "${ACTIVE_TEST}" ]]; then
        TEST_STATUS[${ACTIVE_TEST}]=ERROR
    fi

    {
        report_border
        report_line " Relatorio Final"
        report_line ""
        report_line "Repository: ${github_link}"
        report_line "Branch: ${monan_branch}"
        report_line "Experiment: ${EXP}"
        report_line ""

        report_group "Compiler TESTS ...................................." "${RUN_COMPILERS}" \
            GNU_00Z_24H_10KM "    Gnu ......................................." \
            CRAY_00Z_24H_10KM "    CRAY ......................................" \
            NVIDIA_00Z_24H_10KM "    NVIDIA ...................................."
        report_group "OPERATIONAL TESTS ................................." "${RUN_OPERATIONAL}" \
            OPER_264_00Z_INTEL "    OPER_264_00Z_INTEL ......................." \
            OPER_120_12Z_INTEL "    OPER_120_12Z_INTEL ......................."
        report_group "Resolution TESTS .................................." "${RUN_RESOLUTION}" \
            RES_120KM_48H_00Z_INTEL "    RES_120KM_48H_00Z_INTEL Test ............." \
            RES_60KM_48H_00Z_INTEL "    RES_60KM_48H_00Z_INTEL Test .............." \
            RES_30KM_48H_00Z_INTEL "    RES_30KM_48H_00Z_INTEL Test .............." \
            RES_24KM_48H_00Z_INTEL "    RES_24KM_48H_00Z_INTEL Test .............."
        report_group "Reproducibility ..................................." "${RUN_REPRODUCIBILITY}" \
            REPRO_24H_00Z_10KM_INTEL "    Repro_24H_00Z_10KM_INTEL .................."
        report_group "DEBUG Test ........................................" "${RUN_DEBUG}" \
            DEBUG_6H_00Z_10KM_INTEL "    DEBUG_6H_00Z_10KM_INTEL ..................."
        report_group "SIMPLE TEST ......................................." "${RUN_SIMPLE}" \
            SIMPLE_6H_00Z_30KM_INTEL "    SIMPLE_6H_00Z_30KM_INTEL .................."
        local gerar_p1_report=()
        local p1_date
        for p1_date in "${GERAR_P1_DATES[@]}"; do
            gerar_p1_report+=("GERAR_P1_${p1_date}" "    GERAR_P1_${p1_date}_10KM_${GERAR_P1_FCST}H_INTEL")
        done
        report_group "GERAR_P1 (${GERAR_P1_FCST}H) ................................" "${RUN_GERAR_P1}" "${gerar_p1_report[@]}"
        report_line "# FIM #"
        report_border
    } > "${TEST_REPORT}"

    echo "Relatorio final salvo em: ${TEST_REPORT}"
    exit "${exit_code}"
}

trap write_final_report EXIT

COMPILER=intel
set_compiler() {
    COMPILER="$1"
    sed -i "s/^export COMPILER=.*/export COMPILER=${COMPILER}/" setenv.bash
    chmod 755 setenv.bash
    #$(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
}

run_model_case() {
    local res="$1"
    local date="$2"
    local fcst="$3"
    local output="$4"
    local mark_case="${5:-true}"

    echo ""
    echo "===== RUN ${output} ====="
    echo "EXP=${EXP} RES=${res} DATE=${date} FCST=${fcst} COMPILER=${COMPILER}"

    time ${SCRIPTS}/2.pre_processing.bash ${EXP} ${res} ${date} ${fcst}
    time ${SCRIPTS}/3.run_model.bash ${EXP} ${res} ${date} ${fcst}
    time ${SCRIPTS}/4.run_post.bash ${EXP} ${res} ${date} ${fcst}

    if [[ -d ${DATAOUT}/${date}/Model ]]; then
        mv ${DATAOUT}/${date}/ ${DATAOUT}/${date}${output}
    else
        echo "Model output not found: ${DATAOUT}/${date}/Model" >&2
        return 1
    fi

    if [[ "${mark_case}" == true ]]; then mark_test_ok; fi
}

function run_operational_tests {
    echo ""
    echo "===== OPERATIONAL TESTS - INTEL, 10 KM ====="

    ACTIVE_TEST="OPER_264_00Z_INTEL"
    node=12
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    comp=intel
    comp_label=INTEL
    set_compiler ${comp}
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}

    RES=${RES_10KM}
    res_label=10KM

    # 00Z
    FCST=264
    output_suffix="_TESTE_OPERACIONAL_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    # 12Z
    FCST=120
    output_suffix="_TESTE_OPERACIONAL_${res_label}_${FCST}H_${comp_label}"
    ACTIVE_TEST="OPER_120_12Z_INTEL"
    run_model_case ${RES} ${DATE_12Z} ${FCST} ${output_suffix}
    
    echo "===== OPERATIONAL TESTS FINISHED ====="
}

function run_resolution_tests {
    echo ""
    echo "===== RESOLUTION TESTS - INTEL, 00Z - 48h fcst ====="

    ACTIVE_TEST="RES_120KM_48H_00Z_INTEL"
    node=8
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    comp=intel
    comp_label=INTEL
    set_compiler ${comp}
    FCST=48
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}

    RES=${RES_120KM}
    res_label=120KM
    output_suffix="_TESTE_RESOLUCAO_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    RES=${RES_60KM}
    res_label=60KM
    output_suffix="_TESTE_RESOLUCAO_${res_label}_${FCST}H_${comp_label}"
    ACTIVE_TEST="RES_60KM_48H_00Z_INTEL"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    RES=${RES_30KM}
    res_label=30KM
    output_suffix="_TESTE_RESOLUCAO_${res_label}_${FCST}H_${comp_label}"
    ACTIVE_TEST="RES_30KM_48H_00Z_INTEL"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    RES=${RES_24KM}
    res_label=24KM
    output_suffix="_TESTE_RESOLUCAO_${res_label}_${FCST}H_${comp_label}"
    ACTIVE_TEST="RES_24KM_48H_00Z_INTEL"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}
    
    echo "===== RESOLUTION TESTS FINISHED ====="
}

function run_debug_tests {
    echo ""
    
    ACTIVE_TEST="DEBUG_6H_00Z_10KM_INTEL"
    node=12
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    comp=intel
    comp_label=INTEL
    set_compiler ${comp}
    RES=${RES_10KM}
    res_label=10KM
    YYYYMMDDHHi=${DATE_00Z}
    FCST=6

    echo "===== DEBUG TEST - ${comp_label}, ${res_label}, 00Z, ${FCST}H ====="

    # Add DEBUG=true to the atmosphere build line in 1.install_monan.bash.
    sed -i 's/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single DEBUG=true/' ${SCRIPTS}/1.install_monan.bash
    chmod 755 ${SCRIPTS}/1.install_monan.bash

    if ! time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}; then
        sed -i 's/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single DEBUG=true/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single/' ${SCRIPTS}/1.install_monan.bash
        chmod 755 ${SCRIPTS}/1.install_monan.bash
        return 1
    fi

    output_suffix="_TESTE_DEBUG_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${YYYYMMDDHHi} ${FCST} ${output_suffix}

    # Restore the normal build line after the DEBUG test finishes.
    ACTIVE_TEST="DEBUG_6H_00Z_10KM_INTEL"
    sed -i 's/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single DEBUG=true/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single/' ${SCRIPTS}/1.install_monan.bash
    chmod 755 ${SCRIPTS}/1.install_monan.bash
    mark_test_ok
    
    echo "===== DEBUG TESTS FINISHED ====="
}

function run_reproducibility_tests {
    echo ""

    ACTIVE_TEST="REPRO_24H_00Z_10KM_INTEL"
    node=12
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    comp=intel
    
    comp_label=INTEL
    set_compiler ${comp}
    RES=${RES_10KM}
    res_label=10KM
    YYYYMMDDHHi=${DATE_00Z}
    FCST=120

    echo "===== REPRODUCIBILITY TESTS - ${comp_label}, ${res_label}, 00Z, ${FCST}H ====="

    # Install once; each run_model_case performs its normal pre-processing,
    # model run, post-processing, and moves the complete dataout/<date> folder.
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}

    output_repro_1="_TESTE_REPRODUCIBILIDADE_${res_label}_${FCST}H_${comp_label}_REPRO_1"
    output_repro_2="_TESTE_REPRODUCIBILIDADE_${res_label}_${FCST}H_${comp_label}_REPRO_2"

    echo "===== REPRODUCIBILITY RUN 1 ====="
    run_model_case ${RES} ${YYYYMMDDHHi} ${FCST} ${output_repro_1} false

    echo "===== REPRODUCIBILITY RUN 2 ====="
    run_model_case ${RES} ${YYYYMMDDHHi} ${FCST} ${output_repro_2} false

    dir1=${DATAOUT}/${YYYYMMDDHHi}${output_repro_1}
    dir2=${DATAOUT}/${YYYYMMDDHHi}${output_repro_2}

    module purge
    module load cray-netcdf-hdf5parallel/4.9.0.15
    module load cray-hdf5-parallel/1.14.3.3
    module load libfabric/1.22.0
    module load nccmp/1.10.0.0
    module load cdo

    data=${YYYYMMDDHHi}
    data2=${YYYYMMDDHHi}
    nfiles=$((FCST / 3 + 1))
    horario=3
    totigual=0
    totdiferente=0
    files_comparados=0
    report_file=${DATAOUT}/reproducibility_${YYYYMMDDHHi}_${res_label}_${FCST}H_${comp_label}.txt
    comparison_details=""

    for i in $(seq 1 ${nfiles}); do
        file1=${dir1}/Model/MONAN_DIAG_G_MOD_${EXP}_${data}_${data2}.00.00.x${RES}L55.nc
        file2=${dir2}/Model/MONAN_DIAG_G_MOD_${EXP}_${data}_${data2}.00.00.x${RES}L55.nc

        resultado_diffn=OK
        resultado_diffv=OK
        resultado_nccmp=OK

        cdo -w diffn ${file1} ${file2} >/dev/null 2>&1 || resultado_diffn=DIFFERENT
        cdo -w diffv ${file1} ${file2} >/dev/null 2>&1 || resultado_diffv=DIFFERENT
        nccmp -d -f -q ${file1} ${file2} >/dev/null 2>&1 || resultado_nccmp=DIFFERENT

        comparison_details+=$'\n===== FILE '"${i}: ${data2}"$' =====\n'
        comparison_details+="CDO diffn: ${resultado_diffn}"$'\n'
        comparison_details+="CDO diffv: ${resultado_diffv}"$'\n'
        comparison_details+="NCCMP: ${resultado_nccmp}"$'\n'

        files_comparados=$((files_comparados + 1))

        if [[ "${resultado_diffn}" == OK && "${resultado_diffv}" == OK && "${resultado_nccmp}" == OK ]]; then
            totigual=$((totigual + 1))
        else
            totdiferente=$((totdiferente + 1))
        fi

        data2=$(date -u -d "${data2:0:8} ${data2:8:2} +${horario} hours" +"%Y%m%d%H")
    done

    if [[ ${totdiferente} -eq 0 && ${totigual} -eq ${nfiles} ]]; then
        resultado_final=REPRODUCIBLE
        mark_test_ok
    else
        resultado_final=NOT_REPRODUCIBLE
        TEST_STATUS[${ACTIVE_TEST}]=ERROR
        ACTIVE_TEST=""
    fi

    {
        echo "===== REPRODUCIBILITY SUMMARY ====="
        echo "Execution date: $(date '+%Y-%m-%d %H:%M:%S')"
        echo "Files compared: ${files_comparados}/${nfiles}"
        echo "Resolution: ${res_label} (${RES})"
        echo "Compiler: ${comp_label}"
        echo "FCST: ${FCST} hours"
        echo "Run 1: $(basename "${dir1}")"
        echo "Run 2: $(basename "${dir2}")"
        echo "Result: ${resultado_final}"
        echo "Total equal: ${totigual}"
        echo "Total different: ${totdiferente}"
        echo ""
        echo "===== COMPARING ${nfiles} OUTPUT FILES ====="
        printf '%s\n' "${comparison_details}"
    } > "${report_file}"

    cat "${report_file}"
    
    echo "===== REPRODUCIBILITY TESTS FINISHED ====="
}

function run_compiler_tests {
    echo ""
    echo "===== COMPILER TESTS - 10 KM, 00Z, 24H ====="

    ACTIVE_TEST="GNU_00Z_24H_10KM"
    node=8
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    RES=${RES_10KM}
    res_label=10KM
    FCST=24

    # GNU
    echo "===== COMPILER: GNU ====="
    comp=gnu
    comp_label=GNU
    set_compiler ${comp}
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}
    output_suffix="_TESTE_COMPILADOR_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    # Cray
    echo "===== COMPILER: CRAY ====="
    comp=cray
    comp_label=CRAY
    ACTIVE_TEST="CRAY_00Z_24H_10KM"
    set_compiler ${comp}
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}
    output_suffix="_TESTE_COMPILADOR_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    # NVHPC
    echo "===== COMPILER: NVHPC ====="
    comp=nvidia
    comp_label=NVHPC
    ACTIVE_TEST="NVIDIA_00Z_24H_10KM"
    set_compiler ${comp}
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}
    output_suffix="_TESTE_COMPILADOR_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}
    
    echo "===== COMPILER TESTS FINISHED ====="
}

function run_simple_tests { 
    echo ""
    echo "===== SIMPLE TEST - 30 KM, 00Z, 06H ====="
    
    ACTIVE_TEST="SIMPLE_6H_00Z_30KM_INTEL"
    node=8
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    RES=${RES_30KM}
    res_label=30KM
    comp=intel
    comp_label=INTEL
    set_compiler ${comp}
    FCST=24
    
    output_suffix="_TESTE_SIMPLES_${res_label}_${FCST}H_${comp_label}"
    
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}
  
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}
    
    echo " ===== SIMPLE TESTS FINISHED ===== "
    
}   

function run_gerar_p1_tests {
    echo ""
    echo "===== GERAR_P1 TEST - INTEL, 10 KM, ${GERAR_P1_FCST}H ====="

    local RES=${RES_10KM}
    local res_label=10KM
    local FCST=${GERAR_P1_FCST}
    local comp=intel
    local comp_label=INTEL
    local YYYYMMDDHHi

    node=12
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash

    set_compiler ${comp}
    ACTIVE_TEST="GERAR_P1_${GERAR_P1_DATES[0]}"

    # Install and compile once, then run the full pipeline for each date.
   # time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}

    for YYYYMMDDHHi in "${GERAR_P1_DATES[@]}"; do
        echo "===== GERAR_P1 DATE: ${YYYYMMDDHHi} ====="
        ACTIVE_TEST="GERAR_P1_${YYYYMMDDHHi}"
        output_suffix="_TESTE_GERAR_P1_${res_label}_${FCST}H_${comp_label}"
        run_model_case ${RES} ${YYYYMMDDHHi} ${FCST} ${output_suffix}
    done

    echo "===== GERAR_P1 TEST FINISHED ====="
}


#======================================================================
# FUNCTION CALLS
#======================================================================
if [[ "$RUN_SIMPLE" == true ]]; then run_simple_tests; fi
if [[ "$RUN_OPERATIONAL" == true ]]; then run_operational_tests; fi
if [[ "$RUN_RESOLUTION" == true ]]; then run_resolution_tests; fi
if [[ "$RUN_DEBUG" == true ]]; then run_debug_tests; fi
if [[ "$RUN_REPRODUCIBILITY" == true ]]; then run_reproducibility_tests; fi
if [[ "$RUN_COMPILERS" == true ]]; then run_compiler_tests; fi
if [[ "$RUN_GERAR_P1" == true ]]; then run_gerar_p1_tests; fi

echo ""
exit
