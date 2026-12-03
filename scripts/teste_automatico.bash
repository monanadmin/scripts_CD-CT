#!/bin/bash
set -e
trap 'echo -e "\n${RED}==>${NC} $(basename "$0") failed.\n"' ERR

# Set environment variables exports:
echo ""
echo -e "\033[1;32m==>\033[0m Moduling environment for MONAN model...\n"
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
#otavio github_link="https://github.com/otaviomf123/MONAN-Model.git"
github_link="https://github.com/marcelo-santini/MONAN-Model.git"
monan_branch=msantini-prod-RH2M
convertmpas_branch=1.2.0
EXP=GFS
RES_10KM=5898242
RES_120KM=40962
RES_60KM=163842
RES_30KM=655362
RES_24KM=1024002
DATE_00Z=2026080100
DATE_12Z=2026080112

#node=12
#$(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
#chmod 755 stools/setenv_PBS_ian_intel.bash
#----------------------------------------------------------------------

#suit test
RUN_OPERATIONAL=true
RUN_RESOLUTION=false
RUN_DEBUG=true
RUN_COMPILERS=false
RUN_REPRODUCIBILITY=false
RUN_SIMPLE=false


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
}

function run_operational_tests {
    echo ""
    echo "===== OPERATIONAL TESTS - INTEL, 10 KM ====="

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
    run_model_case ${RES} ${DATE_12Z} ${FCST} ${output_suffix}
    
    echo "===== OPERATIONAL TESTS FINISHED ====="
}

function run_resolution_tests {
    echo ""
    echo "===== RESOLUTION TESTS - INTEL, 00Z - 48h fcst ====="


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
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    RES=${RES_30KM}
    res_label=30KM
    output_suffix="_TESTE_RESOLUCAO_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    RES=${RES_24KM}
    res_label=24KM
    output_suffix="_TESTE_RESOLUCAO_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}
    
    echo "===== RESOLUTION TESTS FINISHED ====="
}

function run_debug_tests {
    echo ""
    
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
    sed -i 's/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single DEBUG=true/CORE=atmosphere OPENMP=true USE_PIO2=false PRECISION=single/' ${SCRIPTS}/1.install_monan.bash
    chmod 755 ${SCRIPTS}/1.install_monan.bash
    
    echo "===== DEBUG TESTS FINISHED ====="
}

function run_reproducibility_tests {
    echo ""

    node=12
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    comp=intel
    
    comp_label=INTEL
    set_compiler ${comp}
    RES=${RES_10KM}
    res_label=10KM
    YYYYMMDDHHi=${DATE_00Z}
    FCST=24

    echo "===== REPRODUCIBILITY TESTS - ${comp_label}, ${res_label}, 00Z, ${FCST}H ====="

    # Install once; each run_model_case performs its normal pre-processing,
    # model run, post-processing, and moves the complete dataout/<date> folder.
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}

    output_repro_1="_TESTE_REPRODUCIBILIDADE_${res_label}_${FCST}H_${comp_label}_REPRO_1"
    output_repro_2="_TESTE_REPRODUCIBILIDADE_${res_label}_${FCST}H_${comp_label}_REPRO_2"

    echo "===== REPRODUCIBILITY RUN 1 ====="
    run_model_case ${RES} ${YYYYMMDDHHi} ${FCST} ${output_repro_1}

    echo "===== REPRODUCIBILITY RUN 2 ====="
    run_model_case ${RES} ${YYYYMMDDHHi} ${FCST} ${output_repro_2}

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
    else
        resultado_final=NOT_REPRODUCIBLE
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


    node=12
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
    set_compiler ${comp}
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}
    output_suffix="_TESTE_COMPILADOR_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}

    # NVHPC
    echo "===== COMPILER: NVHPC ====="
    comp=nvidia
    comp_label=NVHPC
    set_compiler ${comp}
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}
    output_suffix="_TESTE_COMPILADOR_${res_label}_${FCST}H_${comp_label}"
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}
    
    echo "===== COMPILER TESTS FINISHED ====="
}

function run_simple_tests { 
    echo ""
    echo "===== SIMPLE TEST - 30 KM, 00Z, 06H ====="
    
    
    node=8
    $(sed -i "s;MODEL_nnodes=.*$;MODEL_nnodes=${node};" stools/setenv_PBS_ian_intel.bash)
    chmod 755 stools/setenv_PBS_ian_intel.bash
    
    RES=${RES_30KM}
    res_label=30KM
    comp=intel
    comp_label=INTEL
    set_compiler ${comp}
    FCST=06
    
    output_suffix="_TESTE_SIMPLES_${res_label}_${FCST}H_${comp_label}"
    
    time ${SCRIPTS}/1.install_monan.bash ${github_link} ${monan_branch} ${convertmpas_branch}
  
    run_model_case ${RES} ${DATE_00Z} ${FCST} ${output_suffix}
    
    echo " ===== SIMPLE TESTS FINISHED ===== "
    
}   


#======================================================================
# FUNCTION CALLS
#======================================================================
[[ "$RUN_SIMPLE" == true ]] && run_simple_tests
[[ "$RUN_OPERATIONAL" == true ]] && run_operational_tests
[[ "$RUN_RESOLUTION" == true ]] && run_resolution_tests
[[ "$RUN_DEBUG" == true ]] && run_debug_tests
[[ "$RUN_REPRODUCIBILITY" == true ]] && run_reproducibility_tests
[[ "$RUN_COMPILERS" == true ]] && run_compiler_tests

echo ""
exit
