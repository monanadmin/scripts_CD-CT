#!/bin/bash
set -e
trap 'echo -e "\n${RED}==>${NC} $(basename "$0") failed.\n"' ERR


#--- Function that shows usage.
function show_usage() {
   echo " Usage: "
   echo ""
   echo " ${0} [-h] [-o] [-z] [-b  BUCKET_UPDATE] [-bc TAG_CONVERT_MPAS]\\"
   echo "    [-bm TAG_MONAN] [-d OUTPUT_DIAG_INT] [-db DEBUG_CODE]\\"
   echo "    [-e EXP] [-f FCST] [-gc GIT_CONVERT_MPAS] [-gm GIT_MONAN]\\"
   echo "    [-i INPUT_PATH] [-l NLEV] [-r RES_MESH] [-s STEP] [-t YYYYMMDDHH]\\"
   echo "    [-v VARTABLE]  "
   echo ""
   echo " List of optional flags: "
   echo ""
   echo " -b  BUCKET_UPDATE   -- how frequently should the bucket for accumulated "
   echo "                        radiation/surface fluxes be updated? Possible values:"
   echo "                        none        -- Do not accumulate these fluxes."
   echo "                        DD_HH:MM:SS -- Bucket to be checked at this interval"
   echo "                                       (e.g., 01_00:00:00). If the interval is"
   echo "                                       shorter than a day, it is fine to"
   echo "                                       suppress the \"DD_\" (e.g., 03:00:00)."
   echo "                                       This is used only by step 3."
   echo " -bc TAG_CONVERT     -- branch or tag name of the MONAN repository. For example:"
   echo "                        \"develop\". This is used only by step 1."
   echo " -bm TAG_MONAN       -- branch or tag name of the MONAN repository. For example:"
   echo "                        \"develop\". This is used only by step 1."
   echo " -d OUTPUT_DIAG_INT  -- Output interval for diagnostic. The format must be"
   echo "                        \"HH:MM:SS\". This is used by steps 3 and 4."
   echo " -db DEBUG_CODE      -- Should MONAN be compiled with debugging flags? "
   echo "                        Supported options are (case insensitive, first letter is"
   echo "                        sufficient): "
   echo "                        no|none|false -- no debugging (default)"
   echo "                        init          -- only init_atmosphere_model will be"
   echo "                                         compiled with debugging flags"
   echo "                        atmosphere    -- only atmosphere_model will be"
   echo "                                         compiled with debugging flags"
   echo "                        both|yes|true -- both init_atmosphere_model and "
   echo "                                         atmosphere_model will be compiled with"
   echo "                                         debugging flags"
   echo " -e EXP              -- Meteorological drivers. Supported options are:"
   echo "                        GFS - Global Forecast System analyses (NCEP)"
   echo "                        ERA - Fifth Generation ECMWF Reanalysis (ECMWF)"
   echo "                              ERA5 is synonym of ERA for this script."
   echo " -f FCST             -- Simulation length in hours, e.g., 24 or 48."
   echo " -gc GIT_CONVERT     -- GitHub handle for MONAN. For example:"
   echo "                        https://github.com/monanadmin/MONAN-Model.git"
   echo "                        This is used only by step 1."
   echo " -gm GIT_MONAN       -- GitHub handle for MONAN. For example:"
   echo "                        https://github.com/monanadmin/MONAN-Model.git"
   echo "                        This is used only by step 1."
   echo " -h                  -- Shows this message."
   echo " -i INPUT_PATH       -- Path containing input data for MONAN. If left empty, the"
   echo "                        default path defined in setenv.bash will be used"
   echo " -l NLEV             -- Number of vertical levels for the output. This is used"
   echo "                        by steps 3 and 4."
   echo " -o                  -- Overwrite static files. This is used only by step 2."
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
   echo " -s STEP             -- Step to run. Options are:"
   echo "                        1 - Compile MONAN executables."
   echo "                        2 - Run pre-processing."
   echo "                        3 - Run atmospheric model."
   echo "                        4 - Run post-processing."
   echo "                        0 - Run all steps 1-4."
   echo " -t YYYYMMDDHH       -- Initial time. For example if 22 Sept 2025 00 UTC, the"
   echo "                        argument should be 2025092200. This is used by steps"
   echo "                        2, 3 and 4."
   echo " -v VARTABLE         -- Suffix for defining which version of the"
   echo "                        stream_list_atmosphere.diagnostics template to use."
   echo "                        The default is OPER. This is used only"
   echo "                        by steps 3 and 4."
   echo " -z                  -- This will remove all files generated by all scripts and"
   echo "                        reset the directory to the original state, except for"
   echo "                        directory \"scripts\"."
   echo ""
   echo " All settings can be defined directly in the script."
   echo ""
}
#---~---




#--- Default input variables:
STEP=1
OVERWRITE=""
github_link_MONAN="https://github.com/monanadmin/MONAN-Model.git"
tag_or_branch_name_MONAN="release/2.0.0-rc"
github_link_CONVERT_MPAS="https://github.com/monanadmin/convert_mpas.git"
tag_or_branch_name_CONVERT_MPAS="release/1.2.0"
DEBUG_CODE="none"
EXP="GFS"
INPUT_PATH=""
RES_MESH=1024002
YYYYMMDDHHi=2026012000
FCST=24
NLEV=55
BUCKET_UPDATE="none"
OUTPUT_DIAG_INTERVAL="03:00:00"
VARTABLE=".OPER"
ZERO_STATE=false
#---~---


#--- Parse arguments.
while [[ ${#} > 0 ]]
do
   key="${1}"
   case ${key} in
   -b)
      BUCKET_UPDATE="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -bc)
      tag_or_branch_name_CONVERT_MPAS="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -bm)
      tag_or_branch_name_MONAN="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -d)
      OUTPUT_DIAG_INTERVAL="${2:?Flag ${1} needs a value}"
      shift 2 # Past flag and argument
      ;;
   -db)
      DEBUG_CODE="${2:?Flag ${1} needs a value}"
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
   -gc)
      github_link_CONVERT_MPAS="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -gm)
      github_link_MONAN="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -h)
      show_usage
      exit 0
      ;;
   -i)
      INPUT_PATH="${2:?Flag ${1} needs a value}"
      shift 2 # Past flag and argument
      ;;
   -l)
      NLEV="${2:?Flag ${1} needs a value}"
      shift 2 # Past flag and argument
      ;;
   -o)
      OVERWRITE="${key}"
      shift 1 # past flag
      ;;
   -r)
      RES_MESH="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -s)
      STEP="${2:?Flag ${1} needs a value}"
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
   -z)
      ZERO_STATE=true
      shift 1 # past flag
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


#--- Set environment variables exports:
. setenv.bash
#---~---



#---~---
#   If the user has set -z, we ask for confirmation before all work is deleted...
#---~---
if ${ZERO_STATE}
then
   echo -e ""
   echo -e "${ORANGE}!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!${NC}"
   echo -e "${ORANGE}!!! WARNING !!! WARNING !!! WARNING !!! WARNING !!!${NC}"
   echo -e "${ORANGE}!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!${NC}"
   echo -e "${ORANGE}==>${NC} This script is about to reset this working case."
   read -p "    Are you sure about this? [y|N] " proceed
   proceed=$(echo ${proceed:-N} | tr [:upper:] [:lower:])
   case "${proceed}" in
   y|yes)
      #---~---
      #   Give one last chance to avoid accidental file deletion.
      #---~---
      echo -e ""
      echo -e ""
      echo -e "${ORANGE}==>${NC} Alright, but mind that this cannot be undone."
      echo -e "${ORANGE}==>${NC} I am giving you a few seconds to cancel this script"
      echo -e "    in case you change your mind. Hit Ctrl+C before the countdown ends."
      echo -e ""
      echo -e ""
      count=11
      while [[ ${count} -gt 1 ]]
      do
         let count=${count}-1
         echo -e "${ORANGE}==>${NC} File deletion will begin in ${count} seconds."
         sleep 1
      done
      /bin/rm -frv ${DATAIN}
      /bin/rm -frv ${DATAOUT}
      /bin/rm -frv ${SOURCES}
      /bin/rm -frv ${EXECS}
      /bin/rm -frv ${DIRHOMED}/run.??????????
      

      #--- Reset setenv files so it returns to vanilla state.
      SYSTEM_SETENV="${SCRIPTS}/stools/setenv_${SYSTEM_KEYC}.bash"
      MAIN_SETENV="${SCRIPTS}/setenv.bash"
      git checkout ${SYSTEM_SETENV}
      git checkout ${MAIN_SETENV}
      #---~---
      ;;
   *)
      #--- Keep files.
      echo -e ""
      echo -e "${GREEN}==>${NC} Keeping all files. To run MONAN, call this script again"
      echo -e "    without the \"-z\" option."
      #---~---
      ;;
   esac

   #---~---
   #   We do not run the scripts when -z is set.
   #---~---
   exit 0
   #---~---
fi
#---~---


#--- If INPUT_PATH is provided, replace the path in setenv.bash
if [[ "${INPUT_PATH}" != "" ]] && [[ -d "${INPUT_PATH}" ]]
then
   SYSTEM_SETENV="${SCRIPTS}/stools/setenv_${SYSTEM_KEYC}.bash"
   sed -i.bck "s,^export DIRDADOS=.*,export DIRDADOS=${INPUT_PATH},g" ${SYSTEM_SETENV}
   /bin/rm -f ${SYSTEM_SETENV}.bck
fi
#---~---


#---~---
#   Make sure the grid resolution settings are valid.
#---~---
case "${RES_MESH}" in
65536002)
   echo -e "${GREEN}==>${NC} Global grid ${RES_MESH}. Resolution ~ 3 km.\n"
   ;;
5898242)
   echo -e "${GREEN}==>${NC} Global grid ${RES_MESH}. Resolution ~ 10 km.\n"
   ;;
2621442)
   echo -e "${GREEN}==>${NC} Global grid ${RES_MESH}. Resolution ~ 15 km.\n"
   ;;
1024002)
   echo -e "${GREEN}==>${NC} Global grid ${RES_MESH}. Resolution ~ 24 km.\n"
   ;;
655362)
   echo -e "${GREEN}==>${NC} Global grid ${RES_MESH}. Resolution ~ 30 km.\n"
   ;;
163842)
   echo -e "${GREEN}==>${NC} Global grid ${RES_MESH}. Resolution ~ 60 km.\n"
   ;;
40962)
   echo -e "${GREEN}==>${NC} Global grid ${RES_MESH}. Resolution ~ 120 km.\n"
   ;;
30km_LAC)
   REGION_LAB="Latin America/Caribbean (excl. Mexico)"
   echo -e "${GREEN}==>${NC} Regional grid ${RES_MESH}. Resolution 30km, ${REGION_LAB}.\n"
   ;;
10km_LAC)
   REGION_LAB="Latin America/Caribbean (excl. Mexico)"
   echo -e "${GREEN}==>${NC} Regional grid ${RES_MESH}. Resolution 10km, ${REGION_LAB}.\n"
   ;;
05km_LAC)
   REGION_LAB="Latin America/Caribbean (excl. Mexico)"
   echo -e "${GREEN}==>${NC} Regional grid ${RES_MESH}. Resolution 5km, ${REGION_LAB}.\n"
   ;;
*)
   echo -e "${ORANGE}****** WARNING ******${NC} \n"
   echo -e "${ORANGE}==>${NC} Provided grid resolution (${RES_MESH}) is not standard.\n"
   echo -e "${ORANGE}==>${NC} We cannot guarantee that MONAN will run fine.\n"
   ;;
esac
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
   echo -e "${ORANGE}****** WARNING ******${NC} \n"
   echo -e "${ORANGE}==>${NC} EXP=\"${EXP}\" is not a recognised value.\n"
   echo -e "${ORANGE}==>${NC} This is supposed to set initial/boundary conditions.\n"
   echo -e "${ORANGE}==>${NC} This case will likely not run.\n"
   ;;
esac
#---~---


#--- Make sure VARTABLE has the leading "-v" if not empty.
if [[ "${VARTABLE}" == "" ]]
then
   dv_VARTABLE=""
else
   dv_VARTABLE="-v ${VARTABLE}"
fi
#---~---


#---~---
#   Select step.
#---~---
case ${STEP} in
0)
   #---~---
   #   Call the script itself four times, passing all the configuration.
   #---~---
   step_now=0
   while [[ ${step_now} -lt 4 ]]
   do
      #--- Update step
      let step_now=${step_now}+1
      #---~---


      #--- Run step
      time ${0} ${OVERWRITE} ${dv_VARTABLE} -b ${BUCKET_UPDATE}                            \
         -bc ${tag_or_branch_name_CONVERT_MPAS} -bm ${tag_or_branch_name_MONAN}            \
         -d ${OUTPUT_DIAG_INTERVAL} -db ${DEBUG_CODE} -e ${EXP} -f ${FCST}                 \
         -gc ${github_link_CONVERT_MPAS} -gm ${github_link_MONAN} -l ${NLEV}               \
         -r ${RES_MESH} -s ${step_now} -t ${YYYYMMDDHHi}
      #---~---
   done
   #---~---
   ;;
1)
   #---~---
   #   STEP 1: Install and compile MONAN and its utility programs.
   #---~---
   time ./1.install_monan.bash -bc ${tag_or_branch_name_CONVERT_MPAS}                      \
      -bm ${tag_or_branch_name_MONAN} -db ${DEBUG_CODE} -gc ${github_link_CONVERT_MPAS}    \
      -gm ${github_link_MONAN}
   #---~---
   ;;
2)
   #---~---
   #   STEP 2: Run the pre-processing step, and make initial/boundary conditions if needed.
   #---~---
   time ./2.pre_processing.bash ${OVERWRITE} -e ${EXP} -f ${FCST} -r ${RES_MESH}           \
      -t ${YYYYMMDDHHi}
   #---~---
   ;;
3)
   #---~---
   #   STEP 3: Run the model.
   #---~---
   time ./3.run_model.bash ${dv_VARTABLE} -b ${BUCKET_UPDATE} -d ${OUTPUT_DIAG_INTERVAL}   \
      -e ${EXP} -f ${FCST} -l ${NLEV} -r ${RES_MESH} -t ${YYYYMMDDHHi}
   #---~---
   ;;
4)
   #---~---
   # STEP 4: Run the post-processing step.
   #---~---
   time ./4.run_post.bash ${dv_VARTABLE} -d ${OUTPUT_DIAG_INTERVAL} -e ${EXP} -f ${FCST}   \
      -l ${NLEV} -r ${RES_MESH} -t ${YYYYMMDDHHi}
   #---~---
   ;;
esac
#---~---
