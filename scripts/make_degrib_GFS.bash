#!/bin/bash 
umask 022

#--- Function that shows usage.
function show_usage() {
   echo " Usage: "
   echo ""
   echo " ${0} [-h] [-f FCST] [-r RES_MESH] [-t YYYYMMDDHH]"
   echo ""
   echo " List of optional flags: "
   echo ""
   echo " -h              -- Shows this message."
   echo ""
   echo " List of **required** flags: "
   echo ""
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
RES_MESH=""
YYYYMMDDHHi=""
FCST=""
#---~---


#--- Parse arguments.
while [[ ${#} > 0 ]]
do
   key="${1}"
   case ${key} in
   -f)
      FCST="${2}"
      shift 2 # past flag and argument
      ;;
   -h)
      show_usage
      exit 0
      ;;
   -r)
      RES_MESH="${2}"
      shift 2 # past flag and argument
      ;;
   -t)
      YYYYMMDDHHi="${2}"
      shift 2 # past flag and argument
      ;;
   *)
      echo "Unknown key-value argument pair."
      show_usage
      exit 2
      ;;
   esac
done
#---~---



#---~---
#   Make sure all settings were provided (unless this will be to clean up runs).
#---~---
if [[ "${RES_MESH}"    == "" ]] || [[ "${YYYYMMDDHHi}" == "" ]] ||
   [[ "${FCST}"        == "" ]]
then
   echo " This script requires some arguments to be set through flags."
   show_usage
   exit 2
fi
#---~---



#---~---
#   EXP must be GFS in this script as it is specific for GFS analyses.
#---~---
EXP="GFS"
#---~---


#--- Set environment variables exports:
. setenv.bash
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

echo ""
echo "---- Make Degrib ${EXP} ----"
echo ""


#--- Set and create standard directories
DIRHOMES=${DIR_SCRIPTS}/scripts_CD-CT;  mkdir -p ${DIRHOMES}  
DIRHOMED=${DIR_DADOS}/scripts_CD-CT;    mkdir -p ${DIRHOMED}  
SCRIPTS=${DIRHOMES}/scripts;            mkdir -p ${SCRIPTS}
DATAIN=${DIRHOMED}/datain;              mkdir -p ${DATAIN}
DATAOUT=${DIRHOMED}/dataout;            mkdir -p ${DATAOUT}
SOURCES=${DIRHOMES}/sources;            mkdir -p ${SOURCES}
EXECS=${DIRHOMED}/execs;                mkdir -p ${EXECS}
#---~---


#--- Find initial and final times.
start_date=${YYYYMMDDHHi:0:4}-${YYYYMMDDHHi:4:2}-${YYYYMMDDHHi:6:2}_${YYYYMMDDHHi:8:2}:00:00
yyyymmddi=${YYYYMMDDHHi:0:8}
hhi=${YYYYMMDDHHi:8:2}
yyyymmddhhf=$(date +"%Y%m%d%H" -d "${yyyymmddi} ${hhi}:00 ${FCST} hours" )
final_date=${yyyymmddhhf:0:4}-${yyyymmddhhf:4:2}-${yyyymmddhhf:6:2}_${yyyymmddhhf:8:2}:00:00
#---~---


#--- Define and create work directories.
export DIRRUN=${DIRHOMED}/run.${YYYYMMDDHHi}
rm -fr ${DIRRUN}
mkdir -p ${DIRRUN}
mkdir -p ${DATAIN}/${YYYYMMDDHHi}
mkdir -p ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs
#---~---

#---~---
#   Machine-specific configurations.
#---~---
case "${HOSTNAME}" in
egeon)
   mkdir -p ${HOME}/local/lib64
   cp -f /usr/lib64/libjasper.so* ${HOME}/local/lib64
   cp -f /usr/lib64/libjpeg.so* ${HOME}/local/lib64
   ;;
esac
#---~---


#--- Set path for potential location of boundary conditions.
OPERDIREXP=${OPERDIR}/${EXP}
BNDDIR=${OPERDIREXP}/0p25/brutos/${YYYYMMDDHHi:0:4}/${YYYYMMDDHHi:4:2}/${YYYYMMDDHHi:6:2}/${YYYYMMDDHHi:8:2}
#---~---


#---~---
#   Search for GFS files in the available directories.
# Priority: IO (Lustre/NetApp) -> GCC MONAN -> DATAIN.
#---~---
if [[ -s "${OPERDIRLGFS}/${YYYYMMDDHHi:0:4}/${YYYYMMDDHHi:4:2}/${YYYYMMDDHHi:6:2}/${YYYYMMDDHHi:8:2}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f000.${YYYYMMDDHHi}.grib2" ]]
then
   BNDDIR="${OPERDIRLGFS}/${YYYYMMDDHHi:0:4}/${YYYYMMDDHHi:4:2}/${YYYYMMDDHHi:6:2}/${YYYYMMDDHHi:8:2}"
elif [[ -s "${BNDDIR}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f000.${YYYYMMDDHHi}.grib2" ]]
then
   : # File already exists in BNDDIR; keep the current directory.
elif [[ -s "${GCCCIS}/${EXP}/${YYYYMMDDHHi:0:4}/${YYYYMMDDHHi}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f000.${YYYYMMDDHHi}.grib2" ]]
then
   BNDDIR="${GCCCIS}/${EXP}/${YYYYMMDDHHi:0:4}/${YYYYMMDDHHi}"
elif [[ -s "${DATAIN}/${EXP}/${YYYYMMDDHHi}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f000.${YYYYMMDDHHi}.grib2" ]]
then
   BNDDIR="${DATAIN}/${EXP}/${YYYYMMDDHHi}"
else
   echo -e "${RED}==>${NC} Boundary condition file not found! - ${EXP}"
   echo -e "${RED}==>${NC} Check ${OPERDIRLGFS}"
   echo -e "${RED}==>${NC} Check ${BNDDIR}"
   echo -e "${RED}==>${NC} Check ${GCCCIS}/${EXP}"
   echo -e "${RED}==>${NC} Check ${DATAIN}/${EXP}"
   exit 1
fi
#---~---

echo -e "\n${EXP} folder located at ${BNDDIR}\n"

#---~---
#   Check that all files needed are found. The check is slightly modified so it checks
# all files and list all missing ones before stopping. This allows users to address all
# missing files before running the script again.
#---~---
files_needed=("${DATAIN}/fixed/x1.${RES_MESH}.static.nc" "${DATAIN}/fixed/Vtable.${EXP}" "${EXECS}/ungrib.exe" "${BNDDIR}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f000.${YYYYMMDDHHi}.grib2")
SUCCESS=true
for file in "${files_needed[@]}"
do
  if [[ ! -s "${file}" ]]
  then
    echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"
    echo -e  "${RED}==>${NC} [${0}] File ${file} was not found. \n"
    SUCCESS=false
  fi
done
#--- Exit if any of the files is missing.
if ! ${SUCCESS}
then
   exit 1
fi
#---~---


#--- Copy relevant files to DIRRUN.
cp -f ${DATAIN}/fixed/x1.${RES_MESH}.static.nc ${DIRRUN}
cp -f ${DATAIN}/fixed/Vtable.${EXP} ${DIRRUN}/Vtable
cp -f ${EXECS}/ungrib.exe ${DIRRUN}
cp -f ${SCRIPTS}/namelists/namelist.wps.TEMPLATE ${DIRRUN}/namelist.wps.TEMPLATE
cp -f ${SCRIPTS}/setenv.bash ${DIRRUN}
cp -f ${SCRIPTS}/link_grib.csh ${DIRRUN}
rm -f ${DIRRUN}/degrib_${EXP}.bash
#---~---


#---~---
#   Copy input files to the working directory.
#---~---
case "${MODERUN}" in
R)
   echo -e "Degribbing GFS data for Regional (limited-area) mode – lateral boundary conditions.\n"
   dt=$((LBCINT / 3600))
   for ((hour=0; hour<=FCST; hour+=dt)); do
      hour_fmt=$(printf "%03d" "$hour")
      echo "Temporarily copying GFS data: gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f${hour_fmt}.${YYYYMMDDHHi}.grib2"
      if ! cp -f ${BNDDIR}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f${hour_fmt}.${YYYYMMDDHHi}.grib2 ${DATAIN}/${YYYYMMDDHHi}; then
         echo -e "\n${RED}===>${NC} ERROR: Failed to copy GFS data.\n"
         exit 1
      fi
   done
   ;;
G)
   echo -e "Degribbing GFS data for Global mode – only initial conditions.\n"
   cp -f ${BNDDIR}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f000.${YYYYMMDDHHi}.grib2 ${DATAIN}/${YYYYMMDDHHi}
   ;;
esac
#---~---


#---~---
#   Initialise script that will actually convert files.
#---~---
case "${SCHEDULER_SYSTEM}" in
GENERIC)
   echo "#!/bin/bash " > ${DIRRUN}/degrib_${EXP}.bash
   ;;
*)
   sed -e "s,#JOBNAME#,${DEGRIB_jobname},g;
   s,#NNODES#,${DEGRIB_nnodes},g;
   s,#NCPUS#,${DEGRIB_ncpus},g;
   s,#NTASKS#,${DEGRIB_ncores},g;
   s,#NTASKSPNODE#,${DEGRIB_ncpn},g;
   s,#NTHREADS#,${DEGRIB_nthreads},g;
   s,#PARTITION#,${DEGRIB_QUEUE},g;
   s,#WALLTIME#,${DEGRIB_walltime},g;
   s,#OUTPUTJOB#,${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/degrib_${EXP}.o,g;
   s,#ERRORJOB#,${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/degrib_${EXP}.e,g" \
   ${SCRIPTS}/stools/submit_${SYSTEM_KEY}.bash_TEMPLATE > ${DIRRUN}/degrib_${EXP}.bash
   ;;
esac
#---~---


#---~---
#   Continue creating script that will actually run the degrib.
#---~---
cat 's/^   //' << EOF0 >> ${DIRRUN}/degrib_${EXP}.bash 

   ulimit -s unlimited
   ulimit -c unlimited
   ulimit -v unlimited

   export PMIX_MCA_gds=hash
   export MODERUN="${MODERUN}"

   export LD_LIBRARY_PATH=\$LD_LIBRARY_PATH:${HOME}/local/lib64

   cd ${DIRRUN}

   . ${SCRIPTS}/setenv.bash

   case "${SCHEDULER_SYSTEM}" in
      SLURM) echo "-- SLURM_JOB_ID: \$SLURM_JOB_ID" ;;
      PBS)   echo "-- PBS_JOBID: \$PBS_JOBID" ;;
   esac

   ldd ungrib.exe

   rm -f GRIBFILE.* namelist.wps

   sed -e "s,#LABELI#,${start_date},g;s,#LABELF#,${final_date},g;s,#LBCINT#,${LBCINT},g;s,#PREFIX#,${EXP},g" \
          ${DIRRUN}/namelist.wps.TEMPLATE > ${DIRRUN}/namelist.wps

   echo ""
   case "${MODERUN}" in
      R) ./link_grib.csh ${DATAIN}/${YYYYMMDDHHi}/gfs.*.grib2 ;;
      G) ./link_grib.csh ${DATAIN}/${YYYYMMDDHHi}/gfs.t${YYYYMMDDHHi:8:2}z.pgrb2.0p25.f000.${YYYYMMDDHHi}.grib2 ;;
   esac

   chmod 755 *
   echo ""
   date
   echo "Submitting job \"ungrib.exe\" using MPI."

   time mpirun -np 1 ./ungrib.exe

   date

   grep "Successful completion of program ungrib.exe" ${DIRRUN}/ungrib.log >& /dev/null

   if [[ \$? -ne 0 ]]
   then
      echo "  BUMMER: Ungrib generation failed for some yet unknown reason."
      echo " "
      tail -10 ${DIRRUN}/ungrib.log
      echo " "
      exit 21
   fi

   #
   # clean up and remove links
   #
   mv ungrib.log ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/ungrib.${start_date}.log
   mv namelist.wps ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/namelist.${start_date}.wps
   case "${MODERUN}" in
      R) mv GFS* ${DATAOUT}/${YYYYMMDDHHi}/Pre ;;
      G) mv GFS\:${start_date:0:13} ${DATAOUT}/${YYYYMMDDHHi}/Pre ;;
   esac
   rm -fr ${DATAIN}/${YYYYMMDDHHi}

   echo "End of degrib Job"
EOF0
#---~---
#   WARNING!! Leave the EOF0 above unindented, otherwise the heredoc will miss it.
#---~---
  
chmod a+x ${DIRRUN}/degrib_${EXP}.bash

case "${SCHEDULER_SYSTEM}" in
SLURM)
   echo -e  "\n${GREEN}==>${NC} sbatch degrib_${EXP}.bash...\n"
   cd ${DIRRUN}
   sbatch --wait ${DIRRUN}/degrib_${EXP}.bash
   ;;
PBS)
   echo -e  "\n${GREEN}==>${NC} qsub degrib_${EXP}.bash...\n"
   cd ${DIRRUN}
   JOBID=$(qsub -W block=true ${DIRRUN}/degrib_${EXP}.bash)
   JOBID=${JOBID%%.*}
   mv ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/degrib_${EXP}.o ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/degrib_${EXP}.o.${JOBID}
   mv ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/degrib_${EXP}.e ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/degrib_${EXP}.e.${JOBID}
   ;;
#GENERIC)
#  echo "Nenhum gerenciador detectado"
#  ${DIRRUN}/degrib_${EXP}.bash
#  ;;
esac

mv ${DIRRUN}/degrib_${EXP}.bash ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs

files_ungrib=("${EXP}:${YYYYMMDDHHi:0:4}-${YYYYMMDDHHi:4:2}-${YYYYMMDDHHi:6:2}_${YYYYMMDDHHi:8:2}")
for file in "${files_ungrib[@]}"
do
  if [[ ! -s ${DATAOUT}/${YYYYMMDDHHi}/Pre/${file} ]]
  then
    echo -e  "\n${RED}==>${NC} ***** FATAL ERROR *****\n"  
    echo -e  "${RED}==>${NC} Degrib failed! At least the file ${file} was not generated at ${DATAIN}/${YYYYMMDDHHi}. \n"
    echo -e  "${RED}==>${NC} Check logs at ${DATAOUT}/${YYYYMMDDHHi}/Pre/logs/degrib.* .\n"
    echo -e  "${RED}==>${NC} Exiting script. \n"
    exit 1
  fi
done

chmod -R 755 ${DATAOUT}/${YYYYMMDDHHi}/Pre/*
rm -fr ${DIRRUN}
