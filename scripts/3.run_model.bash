#!/bin/bash
umask 022
#-----------------------------------------------------------------------------#
# !SCRIPT: run_model
#
# !DESCRIPTION:
#     Script to run the MONAN model over the forecast horizon.
#     
#     Performs the following tasks:
# 
#        o Check all input files before 
#        o Creates the submission script
#        o Submit the model
#        o Verify all files generated
#        
#
#-----------------------------------------------------------------------------#

if [ $# -ne 4 -a $# -ne 1 ]
then
   echo ""
   echo "Instructions: execute the command below"
   echo ""
   echo "${0} EXP RES_MESH LABELI FCST"
   echo ""
   echo "EXP         :: Initial or lateral boundary condition dataset (GFS or ERA)"
   echo "RES_MESH    :: Number of horizontal grid cells (global) or regional mesh identifier (e.g., 655362 for the ~30 km mesh)"
   echo "LABELI      :: Forecast initialization date and time (YYYYMMDDHH), e.g., 2026080100"
   echo "FCST        :: Forecast length in hours (e.g., 24, 36, 48, etc.)"
   echo ""
   echo "Example of a 24-hour forecast:"
   echo "${0} GFS 655362 2026080100 24"
   echo ""
   exit
fi

# Set environment variables exports:
echo ""
echo -e "\033[1;32m==>\033[0m Moduling environment for MONAN model...\n"
. setenv.bash

echo ""
echo "---- Run Model ${monan_branch} ----"
echo ""


# Standart directories variables:---------------------------------------
DIRHOMES=${DIR_SCRIPTS}/${myDIR};  mkdir -p ${DIRHOMES}  
DIRHOMED=${DIR_DADOS}/${myDIR};    mkdir -p ${DIRHOMED}  
SCRIPTS=${DIRHOMES}/scripts;           mkdir -p ${SCRIPTS}
DATAIN=${DIRHOMED}/datain;             mkdir -p ${DATAIN}
DATAOUT=${DIRHOMED}/dataout;           mkdir -p ${DATAOUT}
SOURCES=${DIRHOMES}/sources;           mkdir -p ${SOURCES}
EXECS=${DIRHOMED}/execs;               mkdir -p ${EXECS}
#----------------------------------------------------------------------


# Input variables:--------------------------------------
EXP=${1};         #EXP=GFS
RES=${2};         #RES=1024002
YYYYMMDDHHi=${3}; #YYYYMMDDHHi=2024012000
FCST=${4};        #FCST=6
#-------------------------------------------------------
mkdir -p ${DATAOUT}/${YYYYMMDDHHi}/Model/logs


# Local variables--------------------------------------
start_date=${YYYYMMDDHHi:0:4}-${YYYYMMDDHHi:4:2}-${YYYYMMDDHHi:6:2}_${YYYYMMDDHHi:8:2}:00:00
cores=${MODEL_ncores}
hhi=${YYYYMMDDHHi:8:2}
NLEV=55
CONFIG_CONV_INTERVAL="00:15:00"
CONFIG_CONV_INTERVAL_SEC=$(echo "${CONFIG_CONV_INTERVAL}" | awk -F: '{print ($1 * 3600) + ($2 * 60) + $3}')
VARTABLE=".OPER"
export DIRRUN=${DIRHOMED}/run.${YYYYMMDDHHi}; rm -fr ${DIRRUN}; mkdir -p ${DIRRUN}
#------------------------------------------------------------------------------------



# Variables for flex outpout interval from streams.atmosphere------------------------
t_strout=$(cat ${SCRIPTS}/namelists/${MONANVERSION}/streams.atmosphere.TEMPLATE | sed -n '/<stream name="diagnostics"/,/<\/stream>/s/.*output_interval="\([^"]*\)".*/\1/p')
t_stroutsec=$(echo ${t_strout} | awk -F: '{print ($1 * 3600) + ($2 * 60) + $3}')
t_strouthor=$(echo "scale=4; (${t_stroutsec}/60)/60" | bc)
#------------------------------------------------------------------------------------

# Format to HH:MM:SS t_strout (output_interval)
IFS=":" read -r h m s <<< "${t_strout}"
printf -v t_strout "%02d:%02d:%02d" "$h" "$m" "$s"
# From now on, CONFI_LEN_DISP becames cte = 0.0, pickin up this value from static file.

# Calculating default parameters for different resolutions
# global mesh
if [[ "${RES}" == "40962" ]]; then      #120Km
   CONFIG_DT=600.0
elif [[ "${RES}" == "163842" ]]; then   #60Km
   CONFIG_DT=300.0
elif [[ "${RES}" == "655362" ]]; then   #30Km
   CONFIG_DT=180.0
elif [[ "${RES}" == "1024002" ]]; then  #24Km
   CONFIG_DT=150.0
elif [[ "${RES}" == "2621442" ]]; then  #15Km
   CONFIG_DT=90.0
elif [[ "${RES}" == "5898242" ]]; then  #10Km
   CONFIG_DT=60.0
elif [[ "${RES}" == "23592962" ]]; then  #5km
   CONFIG_DT=30.0
elif [[ "${RES}" == "65536002" ]]; then  #3Km
   CONFIG_DT=18.0
# regional mesh
elif [[ "${RES}" == "30km_LAC" ]]; then #30 km (AMS + Caribe)
   CONFIG_DT=180.0
elif [[ "${RES}" == "10km_LAC" ]]; then #10 km (AMS + Caribe)
   CONFIG_DT=60.0
elif [[ "${RES}" == "05km_LAC" ]]; then #5 km (AMS + Caribe)
   CONFIG_DT=30.0
else
    # Calculating CONFIG_DT for personalized mesh.
    echo -e "Calculating CONFIG_DT for personalized mesh... \n"
    MESH_RES_RAD=$(ncdump -v nominalMinDc ${DATAIN}/fixed/x1.${RES}.grid.nc | grep "nominalMinDc =" | awk '{print $3}')
    MESH_RES_KM=$(awk -v res="${MESH_RES_RAD}" 'BEGIN {printf "%.0f", res * 6371.0}')
    CONFIG_DT_CALC=$((MESH_RES_KM * 6))
    # Check for divisibility by the convection interval
    if (( CONFIG_CONV_INTERVAL_SEC % CONFIG_DT_CALC == 0 )); then
        CONFIG_DT=${CONFIG_DT_CALC}
    else
        CONFIG_DT=$(awk -v dt="${CONFIG_DT_CALC}" -v interval="${CONFIG_CONV_INTERVAL_SEC}" '
            BEGIN {
                for (d = dt; d >= 1; d--) {
                    if (interval % d == 0) {
                        print d
                        exit
                    }
                }
            }
        ')
    fi
    echo -e "  Mesh resolution (nominalMinDc)  : ${MESH_RES_KM} km"
    echo -e "  Config DT calculated (6x mesh)  : ${CONFIG_DT_CALC} s"
    echo -e "  Config DT adjusted (considering CONV_INTERVAL - ${CONFIG_CONV_INTERVAL_SEC} s) : ${CONFIG_DT} s\n"
fi
#-------------------------------------------------------

# Setting configuration to apply or not lateral boundary conditions and output filename
if [[ ${MODERUN} == "R" ]]; then
   APPLY_LBCS=true
   echo -e "Model is running in Regional (limited-area) mode.\n"
elif [[ ${MODERUN} == "G" ]]; then
   APPLY_LBCS=false
   echo -e "Model is running in Global mode.\n"
else
   echo -e  "\n${RED}==>${NC} ***** ATTENTION *****\n"
   echo -e  "${RED}==>${NC} Atmosphere phase fails! Please select MODERUN=R (Regional) or MODERUN=G (Global) in 'setenv.bash' so that MONAN knows whether to read or not lateral boundary conditions.\n"
   echo -e  "${RED}==>${NC} Exiting script. \n"
   exit 1
fi
#-------------------------------------------------------

# Calculating final forecast dates in model namelist format: DD_HH:MM:SS 
# using: start_date(yyyymmdd) + FCST(hh) :
ind=$(printf "%02d\n" $(echo "${FCST}/24" | bc))
inh=$(printf "%02.0f\n" $(echo "((${FCST}/24)-${ind})*24" | bc -l))
DD_HHMMSS_forecast=$(echo "${ind}_${inh}:00:00")


if [ ! -s ${DATAIN}/fixed/x1.${RES}.graph.info.part.${cores} ]
then
   if [ ! -s ${DATAIN}/fixed/x1.${RES}.graph.info ]
   then
      if [[ ${MODERUN} == "G" ]]
      then
         echo -e "${GREEN}==>${NC} downloading meshes tgz files ... \n"
         cd ${DATAIN}/fixed
         if wget https://www2.mmm.ucar.edu/projects/mpas/atmosphere_meshes/x1.${RES}.tar.gz
         then
            tar -xzvf x1.${RES}.tar.gz
            rm -fr x1.${RES}.tar.gz
         else
            echo -e  "\n${RED}==>${NC} ***** ATTENTION *****\n"
            echo -e  "${RED}==>${NC} Run Model phase fails: Global file 'x1.${RES}.tar.gz' not found on 'MPAS atmosphere meshes site'.\n"
            echo -e  "${RED}==>${NC} Exiting script.\n"
            exit 1
         fi
      else
         echo -e  "\n${RED}==>${NC} ***** ATTENTION *****\n"
         echo -e  "${RED}==>${NC} Run Model phase fails: Regional file 'x1.${RES}.graph.info' not found in '${DATAIN}/fixed'.\n"
         echo -e  "${RED}==>${NC} Exiting script.\n"
         exit 1
      fi
   fi
   echo -e "${GREEN}==>${NC} Creating x1.${RES}.graph.info.part.${cores} ... \n"
   cd ${DATAIN}/fixed
   gpmetis -minconn -contig -niter=200 x1.${RES}.graph.info ${cores}
   chmod 755 *
fi

#check config_native_gwd_gsl_static is true you need ugwp_oro_data.nc file
if grep -qE "^\s*config_native_gwd_gsl_static\s*=\s*true\s*(!.*)?$" ${SCRIPTS}/namelists/${MONANVERSION}/namelist.init_atmosphere.STATIC; then
    files_needed=("${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.output" 
                  "${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.diagnostics${VARTABLE}" 
                  "${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.surface" 
                  "${EXECS}/${MONANVERSION}/atmosphere_model" 
                  "${DATAIN}/fixed/x1.${RES}.static.nc" 
                  "${DATAIN}/fixed/x1.${RES}.ugwp_oro_data.nc" 
                  "${DATAIN}/fixed/x1.${RES}.graph.info.part.${cores}" 
                  "${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES}.init.nc" 
                  "${DATAIN}/fixed/Vtable.${EXP}" 
                  "${DATAIN}/fixed/ugwp_limb_tau.nc")
else
    files_needed=("${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.output" 
                  "${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.diagnostics${VARTABLE}" 
                  "${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.surface" 
                  "${EXECS}/${MONANVERSION}/atmosphere_model" 
                  "${DATAIN}/fixed/x1.${RES}.static.nc" 
                  "${DATAIN}/fixed/x1.${RES}.graph.info.part.${cores}" 
                  "${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES}.init.nc" 
                  "${DATAIN}/fixed/Vtable.${EXP}" 
                  "${DATAIN}/fixed/ugwp_limb_tau.nc")
fi

for file in "${files_needed[@]}"
do
  if [ ! -s "${file}" ]
  then
    echo -e  "\n${RED}==>${NC} ***** ATTENTION *****\n"   
    echo -e  "${RED}==>${NC} [${0}] At least the file ${file} was not generated. \n"
    exit 1
  fi
done

cp -f ${EXECS}/${MONANVERSION}/atmosphere_model          ${DIRRUN}
cp -f ${DATAIN}/fixed/*TBL                               ${DIRRUN}
cp -f ${DATAIN}/fixed/*DBL                               ${DIRRUN}
cp -f ${DATAIN}/fixed/*DATA                              ${DIRRUN}
cp -f ${DATAIN}/fixed/x1.${RES}.static.nc                ${DIRRUN}
cp -f ${DATAIN}/fixed/x1.${RES}.graph.info.part.${cores} ${DIRRUN}
cp -f ${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES}.init.nc    ${DIRRUN}
cp -f ${DATAIN}/fixed/Vtable.${EXP}                      ${DIRRUN}
cp -f ${DATAIN}/fixed/ugwp_limb_tau.nc                   ${DIRRUN}

#check config_native_gwd_gsl_static is true you need ugwp_oro_data.nc file
if grep -qE "^\s*config_native_gwd_gsl_static\s*=\s*true\s*(!.*)?$" ${SCRIPTS}/namelists/${MONANVERSION}/namelist.init_atmosphere.STATIC; then
    cp -f ${DATAIN}/fixed/x1.${RES}.ugwp_oro_data.nc ${DIRRUN}
    cp -f ${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.diag_ugwp${VARTABLE} ${DIRRUN}/stream_list.atmosphere.diag_ugwp
else
    : #config_native_gwd_gsl_static is false
fi

if [[ ${MODERUN} == "R" ]]; then
   cp -f ${DATAOUT}/${YYYYMMDDHHi}/Pre/lbc*.nc ${DIRRUN}
fi
if [[ ${EXP} == "GFS" ||  ${EXP} == "ERA" ]]
then
   sed -e "s,#LABELI#,${start_date},g;s,#FCSTS#,${DD_HHMMSS_forecast},g;s,#RES#,${RES},g;
s,#CONFIG_DT#,${CONFIG_DT},g;s,#CONFIG_LEN_DISP#,${CONFIG_LEN_DISP},g;s,#CONFIG_CONV_INTERVAL#,${CONFIG_CONV_INTERVAL},g;s,#APPLY_LBCS#,${APPLY_LBCS},g" \
   ${SCRIPTS}/namelists/${MONANVERSION}/namelist.atmosphere.TEMPLATE > ${DIRRUN}/namelist.atmosphere
   
   sed -e "s,#RES#,${RES},g;s,#RORG#,${MODERUN},g;s,#LBCINT#,${LBCINT},g;s,#CIORIG#,${EXP},g;s,#LABELI#,${YYYYMMDDHHi},g;s,#NLEV#,${NLEV},g" \
   ${SCRIPTS}/namelists/${MONANVERSION}/streams.atmosphere.TEMPLATE > ${DIRRUN}/streams.atmosphere
fi
cp -f ${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.output                 ${DIRRUN}
cp -f ${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.diagnostics${VARTABLE} ${DIRRUN}/stream_list.atmosphere.diagnostics
cp -f ${SCRIPTS}/namelists/${MONANVERSION}/stream_list.atmosphere.surface                ${DIRRUN}
cp -f ${SCRIPTS}/setenv.bash ${DIRRUN}

chmod 755 ${DIRRUN}

rm -f ${DIRRUN}/model.bash 

if [ ${SCHEDULER_SYSTEM} != "GENERIC" ]
then
   sed -e "s,#JOBNAME#,${MODEL_jobname},g;
   s,#NNODES#,${MODEL_nnodes},g;
   s,#NCPUS#,${MODEL_ncpus},g;
   s,#NTASKS#,${MODEL_ncores},g;
   s,#NTASKSPNODE#,${MODEL_ncpn},g;
   s,#NTHREADS#,${MODEL_nthreads},g;
   s,#PARTITION#,${MODEL_QUEUE},g;
   s,#WALLTIME#,${MODEL_walltime},g;
   s,#OUTPUTJOB#,${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.o,g;
   s,#ERRORJOB#,${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.e,g" \
   ${SCRIPTS}/stools/submit_${SYSTEM_KEY}.bash_TEMPLATE > ${DIRRUN}/model.bash 
else
   echo "#!/bin/bash " > ${DIRRUN}/model.bash 
fi

cat << EOF0 >> ${DIRRUN}/model.bash 

export executable=atmosphere_model

ulimit -c unlimited
ulimit -v unlimited
ulimit -s unlimited

cd ${DIRRUN}
. ${SCRIPTS}/setenv.bash

if ${POST_SIMULT}
then
   ${SCRIPTS}/make_postWatcher.bash ${EXP} ${RES} ${YYYYMMDDHHi} ${FCST}
fi


date
beg_secs=\`date +"%s"\`

if [ ${SCHEDULER_SYSTEM} == "SLURM" ]; then
   echo "-- SLURM_JOB_ID: \$SLURM_JOB_ID"
   time mpirun -np ${MODEL_ncores} ./\${executable}
elif [ ${SCHEDULER_SYSTEM} == "PBS" ]; then
   echo "-- PBS_JOBID: \$PBS_JOBID"
   time mpirun --ppn ${MODEL_ncpn} -np ${MODEL_ncores} --depth=${MODEL_nthreads} --cpu-bind depth ./\${executable}
fi

date
end_secs=\`date +"%s"\`

let wallsecs=\$end_secs-\$beg_secs
echo "MONAN time taken by run in seconds is " \$wallsecs

#
# move dataout, clean up and remove files/links
#
cp -f MONAN_DIAG_*                               ${DATAOUT}/${YYYYMMDDHHi}/Model
cp -f ${EXECS}/${MONANVERSION}/MONAN-VERSION.txt ${DATAOUT}/${YYYYMMDDHHi}/Model
cp -f ${EXECS}/${MONANVERSION}/MONAN-VERSION.txt ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/
cp -f ${DIRHOMES}/VERSION.txt                    ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/SCRIPTSCDCT-VERSION.txt
cp -f ${MONANDIR}/README.md                      ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/
cp -f     log.atmosphere.*                       ${DATAOUT}/${YYYYMMDDHHi}/Model/logs
cp -f namelist.atmosphere                        ${DATAOUT}/${YYYYMMDDHHi}/Model/logs
cp -f stream*                                    ${DATAOUT}/${YYYYMMDDHHi}/Model/logs
touch ${DIRRUN}/done.txt
EOF0
chmod a+x ${DIRRUN}/model.bash


case "${SCHEDULER_SYSTEM}" in
   SLURM)
      echo -e  "${GREEN}==>${NC} Submitting MONAN atmosphere model and waiting for finish before exit... \n"
      echo -e  "${GREEN}==>${NC} sbatch model.bash\n"
      cd ${DIRRUN}
      sbatch --wait ${DIRRUN}/model.bash
      ;;
    PBS)
      echo -e  "${GREEN}==>${NC} Submitting MONAN atmosphere model and waiting for finish before exit... \n"
      echo -e  "${GREEN}==>${NC} qsub model.bash...\n"
      cd ${DIRRUN}
      JOBID=$(qsub -W block=true ${DIRRUN}/model.bash)
      JOBID=${JOBID%%.*}
      cp -f ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.o ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.o.${JOBID}
      cp -f ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.e ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.e.${JOBID}
      ;;
#    GENERIC)
#      echo "Nenhum gerenciador detectado"
#      cd ${DIRRUN}
#      ${DIRRUN}/model.bash
#      ;;
esac
cp -f ${DIRRUN}/model.bash ${DATAOUT}/${YYYYMMDDHHi}/Model/logs

#-----Loop que verifica se os arquivos foram gerados corretamente (>0)-----
output_interval=${t_strouthor}
nfiles=$(echo "$FCST/${output_interval} + 1" | bc)
for ii in $(seq 1 ${nfiles})
do
   i=$(printf "%04d" ${ii})
   hh=${YYYYMMDDHHi:8:2}
   currentdate=$(date -d "${YYYYMMDDHHi:0:8} ${hh}:00:00 $(echo "(${i}-1)*${t_strout:0:2}" | bc) hours $(echo "(${i}-1)*${t_strout:3:2}" | bc) minutes $(echo "(${i}-1)*${t_strout:6:2}" | bc) seconds" +"%Y%m%d%H.%M.%S")
   file=MONAN_DIAG_${MODERUN}_MOD_${EXP}_${YYYYMMDDHHi}_${currentdate}.x${RES}L${NLEV}.nc

   if [ ! -s ${DATAOUT}/${YYYYMMDDHHi}/Model/${file} ]
   then
    echo -e  "\n${RED}==>${NC} ***** ATTENTION *****\n"   
    echo -e  "${RED}==>${NC} [${0}] At least the file ${DATAOUT}/${YYYYMMDDHHi}/Model/${file} was not generated. \n"
    exit 1
   fi

done

chmod -R 755 ${DATAOUT}/${YYYYMMDDHHi}/Model/*
if ! ${POST_SIMULT}
then
   rm -fr ${DIRRUN}
fi
echo -e "\n$(basename "$0") completed successfully.\n"
