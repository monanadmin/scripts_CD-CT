#!/bin/bash 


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


echo ""
echo "---- Make LBCs ----"
echo ""


# Local variables--------------------------------------
start_date=${YYYYMMDDHHi:0:4}-${YYYYMMDDHHi:4:2}-${YYYYMMDDHHi:6:2}_${YYYYMMDDHHi:8:2}:00:00
yyyymmddi=${YYYYMMDDHHi:0:8}
hhi=${YYYYMMDDHHi:8:2}
yyyymmddhhf=$(date +"%Y%m%d%H" -d "${yyyymmddi} ${hhi}:00 ${FCST} hours" )
final_date=${yyyymmddhhf:0:4}-${yyyymmddhhf:4:2}-${yyyymmddhhf:6:2}_${yyyymmddhhf:8:2}:00:00
GEODATA=${DATAIN}/WPS_GEOG
cores=${LBCS_ncores}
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
            echo -e  "${RED}==>${NC} Make LBCs phase fails: Global file 'x1.${RES_MESH}.tar.gz' not found on 'MPAS atmosphere meshes site'.\n"
            echo -e  "${RED}==>${NC} Exiting script.\n"
            exit 1
         fi
         ;;
      *)
         echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
         echo -e  "${RED}==>${NC} Make LBCs phase fails: Regional file 'x1.${RES_MESH}.graph.info' not found in '${DATAIN}/fixed.'\n"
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

files_needed=("${SCRIPTS}/namelists/namelist.init_atmosphere.LBCS" "${SCRIPTS}/namelists/streams.init_atmosphere.LBCS" "${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores}" "${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES_MESH}.init.nc" "${EXECS}/init_atmosphere_model")
for file in "${files_needed[@]}"
do
  if [[ ! -s "${file}" ]]
  then
    echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"  
    echo -e  "${RED}==>${NC} [${0}] At least the file ${file} was not generated. \n"
    exit 1
  fi
done

sed -e "s,#LABELI#,${start_date},g;s,#LABELF#,${final_date},g;s,#GEODAT#,${GEODATA},g;s,#LBCINT#,${LBCINT},g;s,#RES#,${RES_MESH},g;s,#EXP#,${EXP},g" \
	 ${SCRIPTS}/namelists/namelist.init_atmosphere.LBCS > ${DIRRUN}/namelist.init_atmosphere

sed -e "s,#RES#,${RES_MESH},g;s,#LBCINT#,${LBCINT},g" \
    ${SCRIPTS}/namelists/streams.init_atmosphere.LBCS > ${DIRRUN}/streams.init_atmosphere

cp -f ${DATAIN}/fixed/x1.${RES_MESH}.graph.info.part.${cores} ${DIRRUN}
cp -f ${DATAOUT}/${YYYYMMDDHHi}/Pre/x1.${RES_MESH}.init.nc ${DIRRUN}
cp -f ${DATAOUT}/${YYYYMMDDHHi}/Pre/${EXP}\:* ${DIRRUN}
cp -f ${EXECS}/init_atmosphere_model ${DIRRUN}

cp -f ${SCRIPTS}/setenv.bash ${DIRRUN}
rm -f ${DIRRUN}/lbcs.bash 

case "${SCHEDULER_SYSTEM}" in
GENERIC)
   echo "#!/bin/bash " > ${DIRRUN}/lbcs.bash 
   ;;
*)
   sed -e "s,#JOBNAME#,${LBCS_jobname},g;
   s,#NNODES#,${LBCS_nnodes},g;
   s,#NCPUS#,${LBCS_ncpus},g;
   s,#NTASKS#,${LBCS_ncores},g;
   s,#NTASKSPNODE#,${LBCS_ncpn},g;
   s,#NTHREADS#,${LBCS_nthreads},g;
   s,#PARTITION#,${LBCS_QUEUE},g;
   s,#WALLTIME#,${LBCS_walltime},g;
   s,#OUTPUTJOB#,${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/lbcs.o,g;
   s,#ERRORJOB#,${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/lbcs.e,g" \
   ${SCRIPTS}/stools/submit_${SYSTEM_KEY}.bash_TEMPLATE > ${DIRRUN}/lbcs.bash 
   ;;
esac


sed 's/^   //' << EOF0 >> ${DIRRUN}/lbcs.bash 

   export executable=init_atmosphere_model

   ulimit -c unlimited
   ulimit -v unlimited
   ulimit -s unlimited

   . ${SCRIPTS}/setenv.bash

   cd ${DIRRUN}

   case "${SCHEDULER_SYSTEM}" in
   SLURM)
      echo "-- SLURM_JOB_ID: \$SLURM_JOB_ID"
      time mpirun -np ${LBCS_ncores} ./\${executable}
      ;;
   PBS)
      echo "-- PBS_JOBID: \$PBS_JOBID"
      time mpirun --ppn ${LBCS_ncpn} -np ${LBCS_ncores} --depth=${LBCS_nthreads} --cpu-bind depth ./\${executable}
      ;;
   esac

   date

   mv ${DIRRUN}/log.init_atmosphere.0000.out ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/log.init_atmosphere.0000.${RES_MESH}.lbcs.nc.${YYYYMMDDHHi}.out
   mv ${DIRRUN}/namelist.init_atmosphere ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/namelist.init_atmosphere.lbcs
   mv ${DIRRUN}/streams.init_atmosphere ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/streams.init_atmosphere.lbcs
   mv ${DIRRUN}/x1.${RES_MESH}.init.nc ${DATAOUT}/${YYYYMMDDHHi}/Pre
   mv ${DIRRUN}/lbc*.nc ${DATAOUT}/${YYYYMMDDHHi}/Pre

EOF0
#--- WARNING! Do not indent the EOF0 above, otherwise the heredoc will miss it.

chmod a+x ${DIRRUN}/lbcs.bash

case "${SCHEDULER_SYSTEM}" in
SLURM)
   echo -e  "\n${GREEN}==>${NC} sbatch lbcs.bash...\n"
   cd ${DIRRUN}
   sbatch --wait ${DIRRUN}/lbcs.bash
   ;;
PBS)
   echo -e  "\n${GREEN}==>${NC} qsub lbcs.bash...\n"
   cd ${DIRRUN}
   JOBID=$(qsub -W block=true ${DIRRUN}/lbcs.bash)
   JOBID=${JOBID%%.*}
   mv ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/lbcs.o ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/lbcs.o.${JOBID}
   mv ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/lbcs.e ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/lbcs.e.${JOBID}
   ;;
#GENERIC)
#  echo "Nenhum gerenciador detectado"
#  cd ${DIRRUN}
#  ${DIRRUN}/lbcs.bash
#  ;;
esac
mv ${DIRRUN}/lbcs.bash ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs

if [[ -z "$(ls ${DATAOUT}/${YYYYMMDDHHi}/Pre/lbc* 2>/dev/null)" ]]
then
  echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
  echo -e  "${RED}==>${NC} LBC phase failed! Check logs at ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/lbcs.* .\n"
  echo -e  "${RED}==>${NC} Exiting script. \n"
  exit 1
fi

chmod -R 755 ${DATAOUT}/${YYYYMMDDHHi}/Pre/*
rm -fr ${DIRRUN}
