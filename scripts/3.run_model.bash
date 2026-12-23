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


#--- Function that shows usage.
function show_usage() {
   echo " Usage: "
   echo ""
   echo " ${0} [-h] [-b BUCKET_UPDATE] [-d OUTPUT_DIAG_INT] \\"
   echo "    [-e EXP ] [-f FCST] [-l NLEV] [-r RES_MESH] [-t YYYYMMDDHH] \\"
   echo "    [-v VARTABLE]"
   echo ""
   echo " List of optional flags: "
   echo ""
   echo " -h                  -- Shows this message."
   echo ""
   echo " List of **required** flags when -c is not set: "
   echo ""
   echo " -b  BUCKET_UPDATE   -- how frequently should the bucket for accumulated "
   echo "                        radiation/surface fluxes be updated? Possible values:"
   echo "                        none        -- Do not accumulate these fluxes."
   echo "                        DD_HH:MM:SS -- Bucket to be checked at this interval"
   echo "                                       (e.g., 01_00:00:00). If the interval is"
   echo "                                       shorter than a day, it is fine to"
   echo "                                       suppress the \"DD_\" (e.g., 03:00:00)."
   echo "                                       This is used only by step 3."
   echo " -d OUTPUT_DIAG_INT  -- Output interval for diagnostic. The format must be"
   echo "                        \"HH:MM:SS\""
   echo " -e EXP              -- Meteorological drivers. Supported options are:"
   echo "                        GFS - Global Forecast System analyses (NCEP)"
   echo "                        ERA - Fifth Generation ECMWF Reanalysis (ECMWF)"
   echo "                              ERA5 is synonym of ERA for this script."
   echo " -f FCST             -- Simulation length in hours, e.g., 24 or 48."
   echo " -l NLEV             -- Number of vertical levels for the output."
   echo " -r RES_MESH         -- grid resolution and mesh. Standard options are:"
   echo "                        65536002 - ~ 3 km, global)"
   echo "                        5898242  - ~ 10 km, global)"
   echo "                        2621442  - ~ 15 km, global)"
   echo "                        1024002  - ~ 24 km, global)"
   echo "                        655362   - ~ 30 km, global)"
   echo "                        163842   - ~ 60 km, global)"
   echo "                        40962    - ~ 120 km, global)"
   echo "                        30km_LAC - 30km Latin America/Caribbean (excl. Mexico)"
   echo "                        10km_LAC - 10km Latin America/Caribbean (excl. Mexico)"
   echo "                        05km_LAC - 05km Latin America/Caribbean (excl. Mexico)"
   echo ""
   echo "                        You may try non-standard grids and meshes, but there is"
   echo "                        no guarantee MONAN will run fine."
   echo ""
   echo " -t YYYYMMDDHH       -- Initial time. For example if 22 Sept 2025 00 UTC,"
   echo "                        set it to: 2025092200"
   echo " -v VARTABLE         -- Suffix for defining which version of the"
   echo "                        stream_list_atmosphere.diagnostics template to use,"
   echo "                        for example OPER or SFC."
   echo ""
}
#---~---




#--- Default input variables:
EXP=""
RES_MESH=""
YYYYMMDDHHi=""
FCST=""
NLEV=""
BUCKET_UPDATE=""
OUTPUT_DIAG_INTERVAL=""
VARTABLE=""
#---~---


#--- Parse arguments.
while [[ ${#} > 0 ]]
do
   key="${1}"
   case ${key} in
   -b)
      BUCKET_UPDATE="${2:?Flag ${1} needs a value}"
      shift 2 # Past flag and argument
      ;;
   -d)
      OUTPUT_DIAG_INTERVAL="${2:?Flag ${1} needs a value}"
      shift 2 # Past flag and argument
      ;;
   -e)
      EXP="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -f)
      FCST="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -h)
      show_usage
      exit 0
      ;;
   -l)
      NLEV="${2:?Flag ${1} needs a value}"
      shift 2 # Past flag and argument
      ;;
   -r)
      RES_MESH="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -t)
      YYYYMMDDHHi="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -v)
      : "${2:?Flag ${1} needs a value}"
      VFIRST=$(echo ${2} | cut -c 1-1)
      case "${VFIRST}" in
         .) VARTABLE="${2}"  ;;
         *) VARTABLE=".${2}" ;;
      esac      
      shift 2 # past flag and argument
      ;;
   *)
      echo ""
      echo " Option \"${key}\" is not valid."
      echo ""
      show_usage
      echo ""
      echo " *** FATAL ERROR! ***"
      echo " Unknown key or key-value argument pair."
      echo ""
      exit 2
      ;;
   esac
done
#---~---



#---~---
#   Make sure all required settings were provided.
#---~---
if [[ "${BUCKET_UPDATE}"        == "" ]] || [[ "${EXP}"                  == "" ]] ||
   [[ "${RES_MESH}"             == "" ]] || [[ "${YYYYMMDDHHi}"          == "" ]] ||
   [[ "${FCST}"                 == "" ]] || [[ "${NLEV}"                 == "" ]] ||
   [[ "${OUTPUT_DIAG_INTERVAL}" == "" ]] ||
   [[ "${VARTABLE}"             == "" ]]
then
   echo " This script requires some arguments to be set through flags."
   show_usage
   exit 2
fi
#---~---



#---~---
#   Make sure the driver is recognised.
#---~---
case "${EXP}" in
ERA|ERA5)
   echo -e "${GREEN}==>${NC} Initial/boundary conditions: ERA5.\n"
   EXP="ERA"
   ;;
GFS)
   echo -e "${GREEN}==>${NC} Initial/boundary conditions: GFS.\n"
   ;;
*)
   echo -e "${RED}****** FATAL ERROR ******${NC} \n"
   echo -e "${RED}==>${NC} EXP=\"${EXP}\" is not a recognised value.\n"
   echo -e "${RED}==>${NC} See usage for valid options.\n"
   show_usage
   exit 2
   ;;
esac
#---~---



#---~---
#   Decide whether this is a global or regional run.
#---~---
case "${RES_MESH}" in
?*_?*|*[Ll][Aa][Cc])
   echo -e "${GREEN}==>${NC} Regional simulation.\n"
   MODERUN="R"
   ;;
*)
   echo -e "${GREEN}==>${NC} Global simulation.\n"
   MODERUN="G"
   ;;
esac

#--- Set environment variables exports:
. setenv.bash
#---~---

echo ""
echo "---- Run Model ----"
echo ""


#--- Set and create standard directories
mkdir -p ${DATAOUT}/${YYYYMMDDHHi}/Model/logs
export DIRRUN=${DIRHOMED}/run.${YYYYMMDDHHi}; rm -fr ${DIRRUN}; mkdir -p ${DIRRUN}
#---~---


# Local variables--------------------------------------
start_date=${YYYYMMDDHHi:0:4}-${YYYYMMDDHHi:4:2}-${YYYYMMDDHHi:6:2}_${YYYYMMDDHHi:8:2}:00:00
cores=${MODEL_ncores}
hhi=${YYYYMMDDHHi:8:2}
#------------------------------------------------------------------------------------

# Variables for flex outpout interval ------------------------
t_strout=${OUTPUT_DIAG_INTERVAL}
t_stroutsec=$(echo ${t_strout} | awk -F: '{print ($1 * 3600) + ($2 * 60) + $3}')
t_strouthor=`echo "scale=4; (${t_stroutsec}/60)/60" | bc`
#------------------------------------------------------------------------------------

# Format to HH:MM:SS t_strout (output_interval)
IFS=":" read -r h m s <<< "${t_strout}"
printf -v t_strout "%02d:%02d:%02d" "$h" "$m" "$s"
# 


#---~---
#   For now, convection time step is fixed regardless of the resolution.
#---~---
CONFIG_CONV_INTERVAL="00:15:00"
CONFIG_CONV_INTERVAL_SEC=$(echo "${CONFIG_CONV_INTERVAL}" | awk -F: '{print ($1 * 3600) + ($2 * 60) + $3}')
#---~---

#---~---
#   Set default parameters according to the requested resolution. CONFIG_LEN_DISP is no
# longer defined in the script. It is by default set to 0, and the value is picked 
# from the static file.
#---~---
case ${RES_MESH} in
65536002)  #3km
   CONFIG_DT=18.0
   ;;
5898242)  #10km
   CONFIG_DT=60.0
   ;;
2621442)  #15Km
   CONFIG_DT=90.0
   ;;
1024002)  #24Km
   CONFIG_DT=150.0
   ;;
655362)  #30Km
   CONFIG_DT=150.0
   ;;
163842)  #60Km
   CONFIG_DT=300.0
   ;;
40962)  #120Km
   CONFIG_DT=600.0
   ;;
30km_LAC) #30 km (Latin America + Caribbean, except Mexico)
   CONFIG_DT=180.0
   ;;
10km_LAC) #10 km (Latin America + Caribbean, except Mexico)
   CONFIG_DT=60.0
   ;;
05km_LAC) #5 km (Latin America + Caribbean, except Mexico)
   CONFIG_DT=30.0
   ;;
*)
   # Calculating CONFIG_DT for personalized mesh.
   echo -e "${GREEN}==>${NC} Calculating CONFIG_DT for personalized mesh... \n"
   MESH_RES_RAD=$(ncdump -v nominalMinDc ${DATAIN}/fixed/x1.${RES_MESH}.grid.nc | grep "nominalMinDc =" | awk '{print $3}')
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
   echo -e " ${GREEN}==>${NC}  Mesh resolution (nominalMinDc)  : ${MESH_RES_KM} km"
   echo -e " ${GREEN}==>${NC}  Config DT calculated (6x mesh)  : ${CONFIG_DT_CALC} s"
   echo -e " ${GREEN}==>${NC}  Config DT adjusted (considering CONV_INTERVAL - ${CONFIG_CONV_INTERVAL_SEC} s) : ${CONFIG_DT} s\n"
   ;;
esac
#---~---

#---~---
#   Configure flags that control whether to apply or skip lateral boundary conditions
# (APPLY_LBCS) and the output file name (RORG).
#---~---
case "${MODERUN}" in
R)
   APPLY_LBCS=true
   echo -e "${GREEN}==>${NC} Model is running in Regional (limited-area) mode.\n"
   RORG=R
   ;;
G)
   APPLY_LBCS=false
   echo -e "${GREEN}==>${NC} Model is running in Global mode.\n"
   RORG=G
   ;;
esac
#---~---

#---~---
#   Calculate final forecast dates in model namelist format: DD_HH:MM:SS 
# using: start_date(yyyymmdd) + FCST(hh) :
#---~---
ind=`printf "%02d\n" $(echo "${FCST}/24" | bc)`
inh=`printf "%02.0f\n" $(echo "((${FCST}/24)-${ind})*24" | bc -l)`
DD_HHMMSS_forecast=$(echo "${ind}_${inh}:00:00")


if [[ ! -s ${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores} ]]
then
   if [[ ! -s ${DATAIN}/fixed/x1.${RES_MESH}.graph.info ]]
   then
      case "${MODERUN}" in
      G)
         echo -e "${GREEN}==>${NC} downloading mesh tgz files ... \n"
         cd ${DATAIN}/fixed
         if wget https://www2.mmm.ucar.edu/projects/mpas/atmosphere_meshes/x1.${RES_MESH}.tar.gz
         then
            tar -xzvf x1.${RES_MESH}.tar.gz
            rm -fr x1.${RES_MESH}.tar.gz
         else
            echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
            echo -e  "${RED}==>${NC} Run Model phase failed: Global file 'x1.${RES_MESH}.tar.gz' not found on 'MPAS atmosphere meshes site'.\n"
            echo -e  "${RED}==>${NC} Exiting script.\n"
            exit 1
         fi
         ;;
      *)
         echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
         echo -e  "${RED}==>${NC} Run Model phase failed: Regional file 'x1.${RES_MESH}.graph.info' not found in '${DATAIN}/fixed'.\n"
         echo -e  "${RED}==>${NC} Exiting script.\n"
         exit 1
         ;;
      esac
   fi
   echo -e "${GREEN}==>${NC} Creating x1.${RES_MESH}.graph.info.part.${cores} ... \n"
   cd ${DATAIN}/fixed
   gpmetis -minconn -contig -niter=200 x1.${RES_MESH}.graph.info ${cores}
   chmod 755 *
fi

#---~---
#   Check config_native_gwd_gsl_static is true you need ugwp_oro_data.nc file
#---~---
if grep -qE "^\s*config_native_gwd_gsl_static\s*=\s*true\s*(!.*)?$" ${SCRIPTS}/namelists/namelist.init_atmosphere.STATIC; then
   files_needed=("${SCRIPTS}/namelists/stream_list.atmosphere.output" "${SCRIPTS}/namelists/stream_list.atmosphere.diagnostics${VARTABLE}" "${SCRIPTS}/namelists/stream_list.atmosphere.surface" "${EXECS}/atmosphere_model" "${DATAIN}/fixed/x1.${RES_MESH}.static.nc" "${DATAIN}/fixed/x1.${RES_MESH}.ugwp_oro_data.nc" "${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores}" "${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES_MESH}.init.nc" "${DATAIN}/fixed/Vtable.${EXP}" "${DATAIN}/fixed/ugwp_limb_tau.nc")
else
   files_needed=("${SCRIPTS}/namelists/stream_list.atmosphere.output" "${SCRIPTS}/namelists/stream_list.atmosphere.diagnostics${VARTABLE}" "${SCRIPTS}/namelists/stream_list.atmosphere.surface" "${EXECS}/atmosphere_model" "${DATAIN}/fixed/x1.${RES_MESH}.static.nc" "${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores}" "${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES_MESH}.init.nc" "${DATAIN}/fixed/Vtable.${EXP}" "${DATAIN}/fixed/ugwp_limb_tau.nc")
fi
#---~---

for file in "${files_needed[@]}"
do
  if [[ ! -s "${file}" ]]
  then
    echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"   
    echo -e  "${RED}==>${NC} [${0}] At least the file ${file} was not generated. \n"
    exit 1
  fi
done

cp -f ${EXECS}/atmosphere_model ${DIRRUN}
cp -f ${DATAIN}/fixed/*TBL ${DIRRUN}
cp -f ${DATAIN}/fixed/*DBL ${DIRRUN}
cp -f ${DATAIN}/fixed/*DATA ${DIRRUN}
cp -f ${DATAIN}/fixed/x1.${RES_MESH}.static.nc ${DIRRUN}
cp -f ${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores} ${DIRRUN}
cp -f ${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES_MESH}.init.nc ${DIRRUN}
cp -f ${DATAIN}/fixed/Vtable.${EXP} ${DIRRUN}
cp -f ${DATAIN}/fixed/ugwp_limb_tau.nc ${DIRRUN}
#check config_native_gwd_gsl_static is true you need ugwp_oro_data.nc file
if grep -qE "^\s*config_native_gwd_gsl_static\s*=\s*true\s*(!.*)?$" ${SCRIPTS}/namelists/namelist.init_atmosphere.STATIC; then
    cp -f ${DATAIN}/fixed/x1.${RES_MESH}.ugwp_oro_data.nc ${DIRRUN}
    cp -f ${SCRIPTS}/namelists/stream_list.atmosphere.diag_ugwp${VARTABLE} ${DIRRUN}/stream_list.atmosphere.diag_ugwp
else
    : #config_native_gwd_gsl_static is false
fi

case "${MODERUN}" in
R)
   cp -f ${DATAOUT}/${YYYYMMDDHHi}/Pre/lbc*.nc ${DIRRUN}
   ;;
esac

# MLo: I replaced the if construction with a case one, as this is a case selection, but I 
#      wonder if the sed commands should be applied in all cases instead of only when EXP 
#      is set to GFS...
case "${EXP}" in
GFS|ERA|ERA5)
   sed -e "s,#LABELI#,${start_date},g;s,#FCSTS#,${DD_HHMMSS_forecast},g;s,#RES#,${RES_MESH},g;s,#BUCKET_UPDATE#,${BUCKET_UPDATE},g;
s,#CONFIG_DT#,${CONFIG_DT},g;s,#CONFIG_LEN_DISP#,${CONFIG_LEN_DISP},g;s,#CONFIG_CONV_INTERVAL#,${CONFIG_CONV_INTERVAL},g;s,#APPLY_LBCS#,${APPLY_LBCS},g" \
   ${SCRIPTS}/namelists/namelist.atmosphere.TEMPLATE > ${DIRRUN}/namelist.atmosphere
   sed -e "s,#RES#,${RES_MESH},g;s,#RORG#,${RORG},g;s,#LBCINT#,${LBCINT},g;s,#CIORIG#,${EXP},g;s,#LABELI#,${YYYYMMDDHHi},g;s,#NLEV#,${NLEV},g" \
   ${SCRIPTS}/namelists/streams.atmosphere.TEMPLATE > ${DIRRUN}/streams.atmosphere
   ;;
esac


cp -f ${SCRIPTS}/namelists/stream_list.atmosphere.output ${DIRRUN}
cp -f ${SCRIPTS}/namelists/stream_list.atmosphere.diagnostics${VARTABLE} ${DIRRUN}/stream_list.atmosphere.diagnostics
cp -f ${SCRIPTS}/namelists/stream_list.atmosphere.surface ${DIRRUN}
cp -f ${SCRIPTS}/setenv.bash ${DIRRUN}

chmod 755 ${DIRRUN}

rm -f ${DIRRUN}/model.bash 

case "${SCHEDULER_SYSTEM}" in
GENERIC)
   echo "#!/bin/bash " > ${DIRRUN}/model.bash
   ;;
*)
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
   ;;
esac

sed 's/^   //' << EOF0 >> ${DIRRUN}/model.bash 

   export executable=atmosphere_model

   ulimit -c unlimited
   ulimit -v unlimited
   ulimit -s unlimited

   cd ${DIRRUN}
   . ${SCRIPTS}/setenv.bash

   date
   beg_secs=\`date +"%s"\`

   case "${SCHEDULER_SYSTEM}" in
   SLURM)
      echo "-- SLURM_JOB_ID: \$SLURM_JOB_ID"
      time mpirun -np ${MODEL_ncores} ./\${executable}
      ;;
   PBS)
      echo "-- PBS_JOBID: \$PBS_JOBID"
      time mpirun --ppn ${MODEL_ncpn} -np ${MODEL_ncores} --depth=${MODEL_nthreads} --cpu-bind depth ./\${executable}
      ;;
   *)
      echo "-- GENERIC:"
      time mpirun -np ${MODEL_ncores} ./\${executable}
      ;;
   esac

   date
   end_secs=\`date +"%s"\`

   let wallsecs=\$end_secs-\$beg_secs
   echo "MONAN time taken by run in seconds is " \$wallsecs

   #
   # move dataout, clean up and remove files/links
   #
   mv MONAN_DIAG_* ${DATAOUT}/${YYYYMMDDHHi}/Model
   cp -f ${EXECS}/MONAN-VERSION.txt ${DATAOUT}/${YYYYMMDDHHi}/Model
   cp -f ${EXECS}/MONAN-VERSION.txt ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/
   cp -f ${DIRHOMES}/VERSION.txt ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/SCRIPTSCDCT-VERSION.txt
   cp -f ${MONANDIR}/README.md ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/
   mv log.atmosphere.* ${DATAOUT}/${YYYYMMDDHHi}/Model/logs
   mv namelist.atmosphere ${DATAOUT}/${YYYYMMDDHHi}/Model/logs
   mv stream* ${DATAOUT}/${YYYYMMDDHHi}/Model/logs
EOF0
#--- WARNING! Do not indent the EOF0 above, otherwise the heredoc will miss it.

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
   mv ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.o ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.o.${JOBID}
   mv ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.e ${DATAOUT}/${YYYYMMDDHHi}/Model/logs/model.bash.e.${JOBID}
   ;;
#GENERIC)
#  echo "Nenhum gerenciador detectado"
#  cd ${DIRRUN}
#  ${DIRRUN}/model.bash
#  ;;
esac
mv ${DIRRUN}/model.bash ${DATAOUT}/${YYYYMMDDHHi}/Model/logs


#---~---
#   Loop that checks whether the files were properly produced or not. 
#---~---
output_interval=${t_strouthor}
nfiles=$(echo "$FCST/$output_interval + 1" | bc)
missed=false
for ii in $(seq 1 ${nfiles})
do
   i=$(printf "%04d" ${ii})
   hh=${YYYYMMDDHHi:8:2}
   currentdate=$(date -d "${YYYYMMDDHHi:0:8} ${hh}:00:00 $(echo "(${i}-1)*${t_strout:0:2}" | bc) hours $(echo "(${i}-1)*${t_strout:3:2}" | bc) minutes $(echo "(${i}-1)*${t_strout:6:2}" | bc) seconds" +"%Y%m%d%H.%M.%S")
   file=MONAN_DIAG_${RORG}_MOD_${EXP}_${YYYYMMDDHHi}_${currentdate}.x${RES_MESH}L${NLEV}.nc

   if [[ ! -s ${DATAOUT}/${YYYYMMDDHHi}/Model/${file} ]]
   then
      if ! ${missed}
      then
         missed=true
         echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
      fi
      echo -e  "${RED}==>${NC} [${0}] File ${DATAOUT}/${YYYYMMDDHHi}/Model/${file} was not generated. \n"
   fi
done

chmod -R 755 ${DATAOUT}/${YYYYMMDDHHi}/Model/*

if ${missed}
then
   exit -1
else
   rm -fr ${DIRRUN}
   echo -e "\n$(basename "$0") completed successfully.\n"
fi
