#!/bin/bash 
umask 022


#--- Function that shows usage.
function show_usage() {
   echo " Usage: "
   echo ""
   echo " ${0} [-h] [-e EXP ] [-f FCST] [-r RES_MESH] [-t YYYYMMDDHH]"
   echo ""
   echo " List of optional flags: "
   echo " -h              -- Shows this message."
   echo ""
   echo " List of **required** flags: "
   echo ""
   echo " -e EXP          -- Meteorological drivers. Supported options are:"
   echo "                    GFS - Global Forecast System analyses (NCEP)"
   echo "                    ERA - Fifth Generation ECMWF Reanalysis (ECMWF)"
   echo "                          ERA5 is synonym of ERA for this script."
   echo " -f FCST         -- Simulation length in hours, e.g., 24 or 48."
   echo " -r RES_MESH     -- grid resolution and mesh. Standard options are:"
   echo "                    65536002 - ~ 3 km, global)"
   echo "                    5898242  - ~ 10 km, global)"
   echo "                    2621442  - ~ 15 km, global)"
   echo "                    1024002  - ~ 24 km, global)"
   echo "                    655362   - ~ 30 km, global)"
   echo "                    163842   - ~ 60 km, global)"
   echo "                    40962    - ~ 120 km, global)"
   echo "                    30km_LAC - 30km Latin America/Caribbean (excl. Mexico)"
   echo "                    10km_LAC - 10km Latin America/Caribbean (excl. Mexico)"
   echo "                    05km_LAC - 05km Latin America/Caribbean (excl. Mexico)"
   echo ""
   echo "                    You may try non-standard grids and meshes, but there is"
   echo "                    no guarantee MONAN will run fine."
   echo ""
   echo " -t YYYYMMDDHH   -- Initial time. For example if 22 Sept 2025 00 UTC, set it to:"
   echo "                    2025092200"
   echo ""
}
#---~---



#--- Default input variables:
EXP=""
RES_MESH=""
YYYYMMDDHHi=""
FCST=""
#---~---


#--- Parse arguments.
while [[ ${#} > 0 ]]
do
   key="${1}"
   case ${key} in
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
   -r)
      RES_MESH="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -t)
      YYYYMMDDHHi="${2:?Flag ${1} needs a value}"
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
if [[ "${EXP}"         == "" ]] || [[ "${RES_MESH}"    == "" ]] ||
   [[ "${YYYYMMDDHHi}" == "" ]] || [[ "${FCST}"        == "" ]]
then
   echo " This script requires some arguments to be set through flags."
   show_usage
   exit 2
fi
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
#---~---


#--- Set environment variables exports:
. setenv.bash
#---~---

echo ""
echo "---- Make Static ----"
echo ""


# Local variables--------------------------------------
GEODATA=${DATAIN}/WPS_GEOG
cores=${STATIC_ncores}
export DIRRUN=${DIRHOMED}/run.${YYYYMMDDHHi}; rm -fr ${DIRRUN}; mkdir -p ${DIRRUN}
#-------------------------------------------------------




if [[ ! -s ${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores} ]]
then
   if [[ ! -s ${DATAIN}/fixed/x1.${RES_MESH}.graph.info ]]
   then
      case "${MODERUN}" in
      G)
         echo -e "${GREEN}==>${NC} Downloading Global meshes tgz files ... \n"
         mkdir -p ${DATAIN}/fixed   
         cd ${DATAIN}/fixed
         if wget https://www2.mmm.ucar.edu/projects/mpas/atmosphere_meshes/x1.${RES_MESH}.tar.gz
         then
            tar -xzvf x1.${RES_MESH}.tar.gz
            rm -fr x1.${RES_MESH}.tar.gz
         else
            echo -e  "\n${RED}==>${NC} ***** ATTENTION *****\n"
            echo -e  "${RED}==>${NC} Make Static phase fails: Global file 'x1.${RES_MESH}.tar.gz' not found on 'MPAS atmosphere meshes site'.\n"
            echo -e  "${RED}==>${NC} Exiting script.\n"
            exit 1
         fi
         ;;
      *)
         echo -e  "\n${RED}==>${NC} ***** ATTENTION *****\n"
         echo -e  "${RED}==>${NC} Make Static phase fails: Regional file 'x1.${RES_MESH}.graph.info' not found in '${DATAIN}/fixed'.\n"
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

files_needed=("${EXECS}/init_atmosphere_model" "${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores}" "${DATAIN}/fixed/x1.${RES_MESH}.grid.nc" "${SCRIPTS}/namelists/namelist.init_atmosphere.STATIC" "${SCRIPTS}/namelists/streams.init_atmosphere.STATIC")
for file in "${files_needed[@]}"
do
  if [[ ! -s "${file}" ]]
  then
    echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"	  
    echo -e  "${RED}==>${NC} [${0}] At least the file ${file} was not generated. \n"
    exit 1
  fi
done


cp -f ${DATAIN}/fixed/*.TBL ${DIRRUN}
cp -f ${DATAIN}/fixed/*.GFS ${DIRRUN}
cp -f ${EXECS}/init_atmosphere_model ${DIRRUN}
cp -f ${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores} ${DIRRUN}
cp -f ${DATAIN}/fixed/x1.${RES_MESH}.grid.nc ${DIRRUN}

sed -e "s,#GEODAT#,${GEODATA},g;s,#RES#,${RES_MESH},g" \
   ${SCRIPTS}/namelists/namelist.init_atmosphere.STATIC \
   > ${DIRRUN}/namelist.init_atmosphere

sed -e "s,#RES#,${RES_MESH},g" \
   ${SCRIPTS}/namelists/streams.init_atmosphere.STATIC \
   > ${DIRRUN}/streams.init_atmosphere

cp -f ${SCRIPTS}/setenv.bash ${DIRRUN}
mkdir -p ${DATAOUT}/logs
rm -f ${DIRRUN}/static.bash 

case "${SCHEDULER_SYSTEM}" in
GENERIC)
   echo "#!/bin/bash " > ${DIRRUN}/static.bash 
   ;;
*)
   sed -e "s,#JOBNAME#,${STATIC_jobname},g;
   s,#NNODES#,${STATIC_nnodes},g;
   s,#NCPUS#,${STATIC_ncpus},g;
   s,#NTASKS#,${STATIC_ncores},g;
   s,#NTASKSPNODE#,${STATIC_ncpn},g;
   s,#NTHREADS#,${STATIC_nthreads},g;
   s,#PARTITION#,${STATIC_QUEUE},g;
   s,#WALLTIME#,${STATIC_walltime},g;
   s,#OUTPUTJOB#,${DATAOUT}/logs/static.bash.o,g;
   s,#ERRORJOB#,${DATAOUT}/logs/static.bash.e,g" \
   ${SCRIPTS}/stools/submit_${SYSTEM_KEY}.bash_TEMPLATE > ${DIRRUN}/static.bash 
   ;;
esac

chmod 755 ${DIRRUN}/*

cat << EOF0 >> ${DIRRUN}/static.bash 

   export executable=init_atmosphere_model

   ulimit -s unlimited
   ulimit -c unlimited
   ulimit -v unlimited

   . ${SCRIPTS}/setenv.bash

   cd ${DIRRUN}
   chmod 755 *

   date
   beg_secs=\`date +"%s"\`

   case "${SCHEDULER_SYSTEM}" in
   SLURM)
      echo "-- SLURM_JOB_ID: \$SLURM_JOB_ID"
      time mpirun -np ${STATIC_ncores} ./\${executable}
      ;;
   PBS)
      echo "-- PBS_JOBID: \$PBS_JOBID"
      time mpirun --ppn ${STATIC_ncpn} -np ${STATIC_ncores} --depth=${STATIC_nthreads} --cpu-bind depth ./\${executable}
      ;;
   #*)
   #   echo "-- GENERIC: "
   #   time mpirun -np ${STATIC_ncores} ./\${executable}
   #   ;;
   esac

   date
   end_secs=\`date +"%s"\`

   let wallsecs=\$end_secs-\$beg_secs
   echo "STATIC time taken by run in seconds is " \$wallsecs

   grep "Finished running" log.init_atmosphere.0000.out >& /dev/null
   if [[ \$? -ne 0 ]]; then
      echo "  BUMMER: Static generation failed for some yet unknown reason."
      echo " "
      tail -10 ${STATICPATH}/log.init_atmosphere.0000.out
      echo " "
      exit 21
   fi

   echo "  ####################################"
   echo "  ### Static completed - \$(date) ####"
   echo "  ####################################"
   echo " "

EOF0
#--- WARNING! Do not indent the EOF0 above, otherwise the heredoc will miss it.


chmod a+x ${DIRRUN}/static.bash
rm -fr ${DATAIN}/fixed/x1.${RES_MESH}.static.nc
rm -fr ${DATAIN}/fixed/x1.${RES_MESH}.ugwp_oro_data.nc

case "${SCHEDULER_SYSTEM}" in
SLURM)
   echo -e  "\n${GREEN}==>${NC} sbatch static.bash...\n"
   cd ${DIRRUN}
   sbatch --wait ${DIRRUN}/static.bash
   ;;
PBS)
   echo -e  "\n${GREEN}==>${NC} qsub static.bash...\n"
   cd ${DIRRUN}
   JOBID=$(qsub -W block=true ${DIRRUN}/static.bash)
   JOBID=${JOBID%%.*}
   mv ${DATAOUT}/logs/static.bash.o ${DATAOUT}/logs/static.bash.o.${JOBID}
   mv ${DATAOUT}/logs/static.bash.e ${DATAOUT}/logs/static.bash.e.${JOBID}
   ;;
#GENERIC)
#  echo "Nenhum gerenciador detectado"
#  cd ${DIRRUN}
#  ${DIRRUN}/model.bash
#  ;;
esac

mv ${DIRRUN}/static.bash ${DATAOUT}/logs/
mv ${DIRRUN}/streams.init_atmosphere ${DATAOUT}/logs/
mv ${DIRRUN}/namelist.init_atmosphere ${DATAOUT}/logs/
mv log.init_atmosphere.* ${DATAOUT}/logs/


if [[ -s ${DIRRUN}/x1.${RES_MESH}.static.nc ]]
then
   mv ${DIRRUN}/x1.${RES_MESH}.static.nc ${DATAIN}/fixed
   chmod 755 ${DATAIN}/fixed/*
else
   echo -e  "\n${RED}==>${NC} ****** FATAL ERROR ******\n"
   echo -e  "${RED}==>${NC} File ${DIRRUN}/x1.${RES_MESH}.static.nc was not created. \n"
   exit 1
fi
#check config_native_gwd_gsl_static is true you need ugwp_oro_data.nc file
if grep -qE "^\s*config_native_gwd_gsl_static\s*=\s*true\s*(!.*)?$" ${SCRIPTS}/namelists/namelist.init_atmosphere.STATIC; then
   if [[ -s ${DIRRUN}/x1.${RES_MESH}.ugwp_oro_data.nc ]]
   then
      mv ${DIRRUN}/x1.${RES_MESH}.ugwp_oro_data.nc ${DATAIN}/fixed
      chmod 755 ${DATAIN}/fixed/*
   else
      echo -e  "${RED}==>${NC} File ${DIRRUN}/x1.${RES_MESH}.ugwp_oro_data.nc was not created. \n"
      exit 1
   fi
else
   : #config_native_gwd_gsl_static is false
fi

chmod -R 755 ${DATAOUT}/logs/*
rm -fr ${DIRRUN}
