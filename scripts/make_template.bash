#!/bin/bash 
umask 022
#-----------------------------------------------------------------------------#
# !SCRIPT: make_template
#
# !DESCRIPTION:
#     Script to run the pos-processing of MONAN model over the forecast horizon.
#     
#     Performs the following tasks:
# 
#        o Check all input files before
#        o Creates the submission script
#        o Submit the post
#        o Verify all files generated
#        
#
#-----------------------------------------------------------------------------#

#--- Function that shows usage.
function show_usage() {
   echo " Usage: "
   echo ""
   echo " ${0} [-h] [-v VARTABLE] [-d OUTPUT_DIAG_INT] [-e EXP ] [-f FCST] \\"
   echo "    [-r RES_MESH] [-t YYYYMMDDHH]"
   echo ""
   echo " List of optional flags: "
   echo ""
   echo " -h                  -- Shows this message."
   echo " -v VARTABLE         -- Suffix for defining which version of the"
   echo "                        stream_list_atmosphere.diagnostics template to use."
   echo "                        The default is OPER."
   echo ""
   echo " List of **required** flags: "
   echo ""
   echo " -d OUTPUT_DIAG_INT  -- Output interval for diagnostic. The format must be"
   echo "                        \"HH:MM:SS\""
   echo " -e EXP              -- Meteorological drivers. Supported options are:"
   echo "                        GFS - Global Forecast System analyses (NCEP)"
   echo "                        ERA - Fifth Generation ECMWF Reanalysis (ECMWF)"
   echo "                              ERA5 is synonym of ERA for this script."
   echo " -f FCST             -- Simulation length in hours, e.g., 24 or 48."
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
   echo ""
}
#---~---




#--- Default input variables:
EXP=""
RES_MESH=""
YYYYMMDDHHi=""
FCST=""
OUTPUT_DIAG_INTERVAL=""
VARTABLE=".OPER"
#---~---


#--- Parse arguments.
while [[ ${#} > 0 ]]
do
   key="${1}"
   case ${key} in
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
if [[ "${EXP}"                  == "" ]] || [[ "${RES_MESH}"             == "" ]] ||
   [[ "${YYYYMMDDHHi}"          == "" ]] || [[ "${FCST}"                 == "" ]] ||
   [[ "${OUTPUT_DIAG_INTERVAL}" == "" ]]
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
   RORG="R"
   ;;
*)
   echo -e "${GREEN}==>${NC} Global simulation.\n"
   RORG="G"
   ;;
esac
#---~---

#--- Set environment variables exports:
. setenv.bash
#---~---

echo ""
echo "---- Make Template .ctl ----"
echo ""


#--- Set and create standard directories
mkdir -p ${DATAOUT}/${YYYYMMDDHHi}/Post/logs
#---~---


#--- Local variables
START_DATE_YYYYMMDD="${YYYYMMDDHHi:0:4}-${YYYYMMDDHHi:4:2}-${YYYYMMDDHHi:6:2}"
START_HH="${YYYYMMDDHHi:8:2}"
export DIRRUN=${DIRHOMED}/run.${YYYYMMDDHHi}; mkdir -p ${DIRRUN}
#---~---

#--- Variables for flexible output intervals.
t_strout=${OUTPUT_DIAG_INTERVAL}
t_stroutsec=`echo ${t_strout} | awk -F: '{print ($1 * 3600) + ($2 * 60) + $3}'`
t_strouthor=`echo "scale=4; (${t_stroutsec}/60)/60" | bc`
t_stroutmin=`echo "${t_stroutsec}/60" | bc`
#---~---

cd ${DIRRUN}

# Format to HH:MM:SS t_strout (output_interval)
IFS=":" read -r h m s <<< "${t_strout}"
printf -v t_strout "%02d:%02d:%02d" "$h" "$m" "$s"

# NLEVS get from t_iso_levels in Registry_isobaric.xml:
if [[ -s ${MONANDIR}/src/core_atmosphere/diagnostics/Registry_isobaric.xml ]]
then
   N_ISOBARIC_LEV=$(grep "t_iso_levels" ${MONANDIR}/src/core_atmosphere/diagnostics/Registry_isobaric.xml | grep definition | cut -d\" -f4)
else
   N_ISOBARIC_LEV=18
fi

output_interval=${t_strouthor}
nfiles=$(echo "$FCST/$output_interval + 1" | bc)

diag_name_post=MONAN_DIAG_${RORG}_POS_${EXP}_${YYYYMMDDHHi}_${YYYYMMDDHHi}.00.00.x${RES_MESH}L${N_ISOBARIC_LEV}.nc
diag_name_templ=MONAN_DIAG_${RORG}_POS_${EXP}_${YYYYMMDDHHi}_%y4%m2%d2%h2.%n2.00.x${RES_MESH}L${N_ISOBARIC_LEV}.nc


rm -fr ${DIRRUN}/qctlinfo.gs
cp -f ${SCRIPTS}/setenv.bash ${DIRRUN}

chmod 755 ${DATAOUT}/${YYYYMMDDHHi}/Post/*
cat > ${DIRRUN}/qctlinfo.gs <<EOGS
'reinit'
'sdfopen ${DATAOUT}/${YYYYMMDDHHi}/Post/${diag_name_post}' 

'q ctlinfo'
say result

'quit'
EOGS


cd ${DIRRUN}

. ${SCRIPTS}/setenv.bash
chmod 755 *


grads -blc "run ${DIRRUN}/qctlinfo.gs" | awk '/dset/,/endvars/' > ${DIRRUN}/qctlinfo.ctl
chmod 755 ${DIRRUN}/qctlinfo.ctl


timectl=$(grep tdef ${DIRRUN}/qctlinfo.ctl | cut -d" " -f4)
sed -i '3a\options template' ${DIRRUN}/qctlinfo.ctl
sed -i "/tdef/c\tdef ${nfiles} linear ${timectl} ${t_stroutmin}mn" ${DIRRUN}/qctlinfo.ctl
sed -i "/dset/c\dset ^${diag_name_templ}" ${DIRRUN}/qctlinfo.ctl

chmod 755 ${DIRRUN}/*
mv ${DIRRUN}/qctlinfo.ctl ${DATAOUT}/${YYYYMMDDHHi}/Post/${diag_name_post}.template.ctl
