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
#---~---



#--- Set environment variables exports:
. setenv.bash
#---~---


# Local variables--------------------------------------
start_date=${YYYYMMDDHHi:0:4}-${YYYYMMDDHHi:4:2}-${YYYYMMDDHHi:6:2}_${YYYYMMDDHHi:8:2}:00:00
GEODATA=${DATAIN}/WPS_GEOG
cores=${INITATMOS_ncores}
export DIRRUN=${DIRHOMED}/run.${YYYYMMDDHHi}; rm -fr ${DIRRUN}; mkdir -p ${DIRRUN}
#-------------------------------------------------------
mkdir -p ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs




if [[ ! -s ${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores} ]]
then
   if [[ ! -s ${DATAIN}/fixed/x1.${RES_MESH}.graph.info ]]
   then
      case "${MODERUN}" in
      G)
         echo -e "${GREEN}==>${NC} downloading meshes tgz files ... \n"
         cd ${DATAIN}/fixed
         if wget https://www2.mmm.ucar.edu/projects/mpas/atmosphere_meshes/x1.${RES_MESH}.tar.gz
         then
            tar -xzvf x1.${RES_MESH}.tar.gz
            rm -fr x1.${RES_MESH}.tar.gz
         else
            echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
            echo -e  "${RED}==>${NC} Make Init Atmosphere phase fails: Global file 'x1.${RES_MESH}.tar.gz' not found on 'MPAS atmosphere meshes site'.\n"
            echo -e  "${RED}==>${NC} Exiting script.\n"
            exit 1
         fi
         ;;
      *)
         echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
         echo -e  "${RED}==>${NC} Make Init Atmosphere phase fails: Regional file 'x1.${RES_MESH}.graph.info' not found in '${DATAIN}/fixed.'\n"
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

#check config_native_gwd_gsl_static is true you need ugwp_oro_data.nc file
if grep -qE "^\s*config_native_gwd_gsl_static\s*=\s*true\s*(!.*)?$" ${SCRIPTS}/namelists/namelist.init_atmosphere.STATIC; then
    files_needed=("${SCRIPTS}/namelists/namelist.init_atmosphere.TEMPLATE" "${SCRIPTS}/namelists/streams.init_atmosphere.TEMPLATE" "${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores}" "${DATAIN}/fixed/x1.${RES_MESH}.static.nc" "${DATAIN}/fixed/x1.${RES_MESH}.ugwp_oro_data.nc" "${DATAOUT}/${YYYYMMDDHHi}/Pre/${EXP}:${start_date:0:13}" "${EXECS}/init_atmosphere_model")
else
    files_needed=("${SCRIPTS}/namelists/namelist.init_atmosphere.TEMPLATE" "${SCRIPTS}/namelists/streams.init_atmosphere.TEMPLATE" "${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores}" "${DATAIN}/fixed/x1.${RES_MESH}.static.nc" "${DATAOUT}/${YYYYMMDDHHi}/Pre/${EXP}:${start_date:0:13}" "${EXECS}/init_atmosphere_model")
fi

for file in "${files_needed[@]}"
do
  if [[ ! -s "${file}" ]]
  then
    echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"	  
    echo -e  "${RED}==>${NC} [${0}] At least the file ${file} was not generated. \n"
    exit 1
  fi
done

case "${MODERUN}" in
R)
   BLEND_BDY_TERRAIN=true
   echo -e "\nInit_atmos is running in Regional (limited-area) mode.\n"
   ;;
G)
   BLEND_BDY_TERRAIN=false
   echo -e "\nInit_atmos is running in Global mode.\n"
   ;;
esac

sed -e "s,#LABELI#,${start_date},g;s,#GEODAT#,${GEODATA},g;s,#RES#,${RES_MESH},g;s,#EXP#,${EXP},g;s,#BLEND_BDY_TERRAIN#,${BLEND_BDY_TERRAIN},g" \
    ${SCRIPTS}/namelists/namelist.init_atmosphere.TEMPLATE > ${DIRRUN}/namelist.init_atmosphere

sed -e "s,#RES#,${RES_MESH},g" \
    ${SCRIPTS}/namelists/streams.init_atmosphere.TEMPLATE > ${DIRRUN}/streams.init_atmosphere

cp -f ${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores} ${DIRRUN}
cp -f ${DATAIN}/fixed/x1.${RES_MESH}.static.nc ${DIRRUN}
cp -f ${DATAIN}/fixed/QNWFA_QNIFA_SIGMA_MONTHLY.dat ${DIRRUN}
cp -f ${DATAOUT}/${YYYYMMDDHHi}/Pre/${EXP}\:${start_date:0:13} ${DIRRUN}
cp -f ${EXECS}/init_atmosphere_model ${DIRRUN}
cp -f ${SCRIPTS}/setenv.bash ${DIRRUN}

chmod 755 ${DIRRUN}/*
chmod 755 ${DATAOUT}/${YYYYMMDDHHi}/Pre/*

rm -f ${DIRRUN}/initatmos.bash 

case "${SCHEDULER_SYSTEM}" in
GENERIC)
   echo "#!/bin/bash " > ${DIRRUN}/initatmos.bash 
   ;;
*)
   sed -e "s,#JOBNAME#,${INITATMOS_jobname},g;
   s,#NNODES#,${INITATMOS_nnodes},g;
   s,#NCPUS#,${INITATMOS_ncpus},g;
   s,#NTASKS#,${INITATMOS_ncores},g;
   s,#NTASKSPNODE#,${INITATMOS_ncpn},g;
   s,#NTHREADS#,${INITATMOS_nthreads},g;
   s,#PARTITION#,${INITATMOS_QUEUE},g;
   s,#WALLTIME#,${INITATMOS_walltime},g;
   s,#OUTPUTJOB#,${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/initatmos.bash.o,g;
   s,#ERRORJOB#,${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/initatmos.bash.e,g" \
   ${SCRIPTS}/stools/submit_${SYSTEM_KEY}.bash_TEMPLATE > ${DIRRUN}/initatmos.bash 
   ;;
esac

sed 's/^   //' << EOF0 >> ${DIRRUN}/initatmos.bash 

   export executable=init_atmosphere_model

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
      time mpirun -np ${INITATMOS_ncores} ./\${executable}
      ;;
   PBS)
      echo "-- PBS_JOBID: \$PBS_JOBID"
      time mpirun --ppn ${INITATMOS_ncpn} -np ${INITATMOS_ncores} --depth=${INITATMOS_nthreads} --cpu-bind depth ./\${executable}
      ;;
   #*)
   #   echo "-- GENERIC:"
   #   time mpirun -np ${INITATMOS_ncores} ./\${executable}
   #   ;;
   esac

   date
   end_secs=\`date +"%s"\`

   let wallsecs=\$end_secs-\$beg_secs
   echo "INITATMOS time taken by run in seconds is " \$wallsecs

   mv ${DIRRUN}/log.init_atmosphere.0000.out ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/log.init_atmosphere.0000.x1.${RES_MESH}.init.nc.${YYYYMMDDHHi}.out
   mv ${DIRRUN}/namelist.init_atmosphere ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs
   mv ${DIRRUN}/streams.init_atmosphere ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs
   mv ${DIRRUN}/x1.${RES_MESH}.init.nc ${DATAOUT}/${YYYYMMDDHHi}/Pre
EOF0
#--- WARNING! Do not indent the EOF0 above, otherwise the heredoc will miss it.


chmod a+x ${DIRRUN}/initatmos.bash

case "${SCHEDULER_SYSTEM}" in
SLURM)
   echo -e  "\n${GREEN}==>${NC} sbatch initatmos.bash...\n"
   cd ${DIRRUN}
   sbatch --wait ${DIRRUN}/initatmos.bash
   ;;
PBS)
   echo -e  "\n${GREEN}==>${NC} qsub initatmos.bash...\n"
   cd ${DIRRUN}
   JOBID=$(qsub -W block=true ${DIRRUN}/initatmos.bash)
   JOBID=${JOBID%%.*}
   mv ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/initatmos.bash.o ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/initatmos.bash.o.${JOBID}
   mv ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/initatmos.bash.e ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/initatmos.bash.e.${JOBID}
   ;;
#GENERIC)
#  echo "No scheduler found"
#  cd ${DIRRUN}
#  ${DIRRUN}/initatmos.bash
#  ;;
esac
mv ${DIRRUN}/initatmos.bash ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs

if [[ ! -s ${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES_MESH}.init.nc ]]
then
  echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
  echo -e  "${RED}==>${NC} Init Atmosphere phase failed! Check logs at ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/initatmos.* .\n"
  echo -e  "${RED}==>${NC} Exiting script. \n"
  exit 1
fi

chmod -R 755 ${DATAOUT}/${YYYYMMDDHHi}/Pre/*
rm -fr ${DIRRUN}
