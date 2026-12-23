#!/bin/bash 
umask 022
#-----------------------------------------------------------------------------#
# !SCRIPT: install_monan
#
# !DESCRIPTION:
#     Script to install the MONAN model and convert_MPAS.
#     
#     Performs the following tasks:
# 
#        o Clone the Monan model github repository in a local directory
#        o Make the script make-all.sh that compiles the Atmosphere Model and the Init Atmosphere Model
#        o As alternative for advanced users, this script creates a simple compile script that just compile the Atmosphere Model
#        o Clone the Convert_mpas tool from the monanadmin repository for convert the output model files in lat-lon grid.
#        o Compile the convert_mpas
#
#-----------------------------------------------------------------------------#


#--- Function that shows usage.
function show_usage() {
   echo " Usage: "
   echo ""
   echo " ${0} [-h] [-bc TAG_CONVERT_MPAS] [-bm TAG_MONAN] [-db DEBUG_CODE] \\"
   echo "    [-gm GIT_MONAN] [-gc GIT_CONVERT_MPAS]"
   echo ""
   echo " List of optional flags: "
   echo ""
   echo " -db DEBUG_CODE  -- Should MONAN be compiled with debugging flags? "
   echo "                    Supported options are (case insensitive, first letter is"
   echo "                    sufficient): "
   echo "                    no|none|false -- no debugging (default)"
   echo "                    init          -- only init_atmosphere_model will be"
   echo "                                     compiled with debugging flags"
   echo "                    atmosphere    -- only atmosphere_model will be"
   echo "                                     compiled with debugging flags"
   echo "                    both|yes|true -- both init_atmosphere_model and "
   echo "                                     atmosphere_model will be compiled with"
   echo "                                     debugging flags"
   echo " -h              -- Shows this message."
   echo ""
   echo " List of **required** flags: "
   echo ""
   echo " -bc TAG_CONVERT -- branch or tag name of the MONAN repository. For example:"
   echo "                    \"develop\"."
   echo " -bm TAG_MONAN   -- branch or tag name of the MONAN repository. For example:"
   echo "                    \"develop\"."
   echo " -gc GIT_CONVERT -- GitHub handle for MONAN. For example:"
   echo "                    https://github.com/monanadmin/MONAN-Model.git"
   echo " -gm GIT_MONAN   -- GitHub handle for MONAN. For example:"
   echo "                    https://github.com/monanadmin/MONAN-Model.git"
   echo ""
}
#---~---




#Functions -------------------------------------------------------------------#
function checkout_system() {
  local source_dir=$1
  local github_link=$2
  local tag_or_branch_name=$3
  if [[ -d "${source_dir}" ]]; then
      echo -e  "${GREEN}==>${NC} Source dir already exists, updating it ...\n"
  else
      echo -e  "${GREEN}==>${NC} Cloning your fork repository...\n"
      git clone ${github_link} ${source_dir}
      if [[ ! -d "${source_dir}" ]]; then
          echo -e "${RED}==>${NC} An error occurred while cloning your fork. Possible causes:  wrong URL, user or password.\n"
          exit 1
      fi
  fi

  cd ${source_dir}
  if git checkout "${tag_or_branch_name}" 2>/dev/null; then
      git pull
      echo -e "${GREEN}==>${NC} Successfully checked out and updated: ${BLUE}${tag_or_branch_name}"
  else
      echo -e "${RED}==>${NC} Failed to check out branch: ${BLUE}${tag_or_branch_name}"
      echo -e "${RED}==>${NC} Please check if you have this branch. Exiting ..."
      exit 1
  fi
  git log | head -1
}

get_github_file() {
    local repo="$1"
    local branch="$2"
    local file="$3"
    repo="${repo%.git}"
    repo="${repo#https://github.com/}"
    curl -fsSL "https://raw.githubusercontent.com/${repo}/${branch}/${file}"
}

#-----------------------------------------------------------------------------#

#---~---
#   Retrieve configuration.
#---~---
#--- Default settings (all empty, except for DEBUG_CODE)
github_link_MONAN=""
tag_or_branch_name_MONAN=""
github_link_CONVERT_MPAS=""
tag_or_branch_name_CONVERT_MPAS=""
DEBUG_CODE="none"
#---~---


#---~---
#   Parse arguments
#---~---
while [[ ${#} > 0 ]]
do
   key="${1}"
   case ${key} in
   -bc)
      tag_or_branch_name_CONVERT_MPAS="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -bm)
      tag_or_branch_name_MONAN="${2:?Flag ${1} needs a value}"
      shift 2 # past flag and argument
      ;;
   -db)
      DEBUG_CODE="${2:?Flag ${1} needs a value}"
      shift 2 # Past flag and argument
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
if [[ "${tag_or_branch_name_CONVERT_MPAS}" == "" ]] ||
   [[ "${tag_or_branch_name_MONAN}"        == "" ]] ||
   [[ "${github_link_CONVERT_MPAS}"        == "" ]] ||
   [[ "${github_link_MONAN}"               == "" ]]
then
   echo " This script requires arguments to be set through flags."
   show_usage
   exit 2
fi
#---~---


#---~---
#   Define debugging flags
#---~---
DEBUG_KEY=$(echo ${DEBUG_CODE} | tr '[:upper:]' '[:lower:]' | cut -c 1-1)
case "${DEBUG_KEY}" in
n|f)
   DEBUG_INIT=""
   DEBUG_ATMOS=""
   ;;
i)
   DEBUG_INIT="DEBUG=true"
   DEBUG_ATMOS=""
   ;;
a)
   DEBUG_INIT=""
   DEBUG_ATMOS="DEBUG=true"
   ;;
b|y|t)
   DEBUG_INIT="DEBUG=true"
   DEBUG_ATMOS="DEBUG=true"
   ;;
*)
   echo " Invalid debugging option (DEBUG_CODE = \"${DEBUG_CODE}\")."
   show_usage
   exit 2
esac
#---~---


#--- Set environment variables exports:
. setenv.bash
#---~---

echo ""
echo "---- Installing the Model ----"
echo ""


# Input variables:-----------------------------------------------------
tag_or_branch_name_MONAN=${tag_or_branch_name_MONAN:="release/2.0.0-rc"}
tag_or_branch_name_CONVERT_MPAS=${tag_or_branch_name_CONVERT_MPAS:="release/1.2.0"}
echo "convert_mpas branch name in use: ${tag_or_branch_name_CONVERT_MPAS}"
#----------------------------------------------------------------------


# Local variables:-----------------------------------------------------
MONANDIR=${SOURCES}/MONAN-Model_${tag_or_branch_name_MONAN}
CONVERT_MPAS_DIR=${SOURCES}/convert_mpas_${tag_or_branch_name_CONVERT_MPAS}
DATE_TIME_NOW=$(date +"%Y%m%d%H%M%S")
CDCTVERSION=$(head -n 1 ${DIRHOMES}/VERSION.txt | xargs)

# Check MONAN version first local and next github file:
if [[ -f ${MONANDIR}/VERSION.txt ]]; then
    MONANVERSION=$(head -n 1 ${MONANDIR}/VERSION.txt)
elif ! MONANVERSION=$(get_github_file "${github_link_MONAN}" "${tag_or_branch_name_MONAN}" "VERSION.txt"); then
    echo -e "\n${RED}==>${NC} FAIL! Unable to retrieve MONAN version file from GitHub, check:"
    echo -e "- Repository:${NC} ${github_link_MONAN}"
    echo -e "- Branch/Tag:${NC} ${tag_or_branch_name_MONAN}\n"
    exit 1
fi

#$(sed -i "s;DIR_SCRIPTS=.*$;DIR_SCRIPTS=$(dirname $(dirname $(pwd)));" setenv.bash)
#$(sed -i "s;DIR_DADOS=.*$;DIR_DADOS=$(dirname $(dirname $(pwd)));" setenv.bash)
$(sed -i "s;MONANDIR=.*$;MONANDIR=${MONANDIR};" setenv.bash)
chmod 755 ${SCRIPTS}/setenv.bash
. ${SCRIPTS}/setenv.bash

#--------------- Check compatible Scritps_CD-CT x MONAN-Model--------------------
echo ""
echo "*********************************************************************************"
echo "* ATTENTION:                                                                    *"
echo "*********************************************************************************"
echo "*                    scripts_CD-CT / MONAN-Model Compatibility                  *"
echo "*********************************************************************************"
echo "*                                                                               *"
echo "*    scripts_CD-CT Version        Compatible MONAN-Model Version                *"
echo "*    ---------------------------  --------------------------------              *"
echo "*    (...)                        (...)                                         *"
echo "*    1.4.0                        1.4.3-rc                                      *"
echo "*    1.4.1                        1.4.4                                         *"
echo "*    1.5.0                        2.0.0-rc                                      *"
echo "*    1.6.0                        1.4.3-rc, 1.4.4, 1.4.5, 2.0.0-rc and develop  *"
echo "*                                                                               *"
echo "*********************************************************************************"
echo ""
echo -e "Your MONAN-Model Version = ${MONANVERSION} -> using the tag/branch: ${tag_or_branch_name_MONAN}"
echo -e "Your Scripts_CD-CT Version = ${CDCTVERSION} -> using the tag/branch: $(git describe --tags --exact-match 2>/dev/null || git branch --show-current)"
echo ""
echo -e "${GREEN}==>${NC} Check compatibility: Scripts_CD-CT x MONAN-Model...\n"
if [[ ! -d ${SCRIPTS}/namelists/${MONANVERSION} ]]
then
   echo -e "${RED}==>${NC} FAIL! 'Scripts_CD-CT' and 'MONAN-Model' versions are incompatible.\n"
   exit 1
else
    echo -e "${GREEN}==>${NC} Compatibility OK.\n"
fi

# --- Copy namelists compatible version-----------------------------------------------------------
echo -e "${GREEN}==>${NC} Copying 'namelists' for the corresponding 'MONAN-Model' x 'Scripts_CD-CT' versions...\n"
if [[ ! -f ${SCRIPTS}/namelists/NMLVERSION.txt ]]; then
   #---first time -> copy all
   cp -r ${SCRIPTS}/namelists/${MONANVERSION}/* ${SCRIPTS}/namelists/
   echo -e "${MONANVERSION}" > ${SCRIPTS}/namelists/NMLVERSION.txt
   echo -e "Copied all namelist files for the first time.\n"
else
   NMLVERSION=$(head -n 1 ${SCRIPTS}/namelists/NMLVERSION.txt | xargs)
   if [[ ${MONANVERSION} == ${NMLVERSION} ]]; then
      #--- other times with same version -> preserve user files
      cp -u ${SCRIPTS}/namelists/${MONANVERSION}/* ${SCRIPTS}/namelists/
      echo -e "${MONANVERSION}" > ${SCRIPTS}/namelists/NMLVERSION.txt
      echo -e "User-modified files preserved; only new/updated namelist files copied.\n"
   else
      #--- MONAN-Model version changed -> force full copy and preserve user-modified files in the backup folder
      if diff -rq "${SCRIPTS}/namelists/${NMLVERSION}" "${SCRIPTS}/namelists/" 2>/dev/null | grep -q "differ"; then
          mkdir -p ${SCRIPTS}/namelists/${NMLVERSION}.user.bkp.${DATE_TIME_NOW}
          for f in ${SCRIPTS}/namelists/${NMLVERSION}/*; do
              fname=$(basename "$f")
              [[ -f "${SCRIPTS}/namelists/${fname}" ]] && cp "${SCRIPTS}/namelists/${fname}" "${SCRIPTS}/namelists/${NMLVERSION}.user.bkp.${DATE_TIME_NOW}/"
          done
          echo -e "Created 'user backup folder' with modified namelist files."
      else
          echo -e "No user modifications. Backup not required."
      fi
      cp -r ${SCRIPTS}/namelists/${MONANVERSION}/* ${SCRIPTS}/namelists/
      echo -e "${MONANVERSION}" > ${SCRIPTS}/namelists/NMLVERSION.txt
      echo -e "MONAN-Model version changed; copied all namelist files and preserved user-modified files, if any, in the 'user' backup folder.\n"
    fi
fi

checkout_system ${MONANDIR} ${github_link_MONAN} ${tag_or_branch_name_MONAN}
checkout_system ${CONVERT_MPAS_DIR} ${github_link_CONVERT_MPAS} ${tag_or_branch_name_CONVERT_MPAS}

rm -rf ${MONANDIR}/default_inputs/ ${MONANDIR}/src/core_atmosphere/physics/physics_wrf/files
rm -f  ${MONANDIR}/stream_list.* ${MONANDIR}/streams.* ${MONANDIR}/namelist.* 
rm -f  ${MONANDIR}/make*.output.atmosphere ${MONANDIR}/make*.output.init_atmosphere ${MONANDIR}/make-all.sh
rm -fr ${MONANDIR}/src/core_atmosphere/inc ${MONANDIR}/src/core_init_atmosphere/inc

#----------------------------------------------------------

#CR: TODO: maybe later move this make script to main scripts directory.
echo ""
echo -e  "${GREEN}==>${NC} Making compile script...\n"

cd ${MONANDIR}
sed 's/^   //' << EOF > make-all.sh
   #!/bin/bash
   #Usage: make target CORE=[core] [options]
   #Example targets:
   #    ifort
   #    gfortran
   #    xlf
   #    pgi
   #    intel-xd2000 :: cptec/inpe ian xd2000
   #Availabe Cores:
   #    atmosphere
   #    init_atmosphere
   #    landice
   #    ocean
   #    seaice
   #    sw
   #    test
   #Available Options:
   #    DEBUG=true    - builds debug version. Default is optimized version.
   #    USE_PAPI=true - builds version using PAPI for timers. Default is off.
   #    TAU=true      - builds version using TAU hooks for profiling. Default is off.
   #    AUTOCLEAN=true    - forces a clean of infrastructure prior to build new core.
   #    GEN_F90=true  - Generates intermediate .f90 files through CPP, and builds with them.
   #    TIMER_LIB=opt - Selects the timer library interface to be used for profiling the model. Options are:
   #                    TIMER_LIB=native - Uses native built-in timers in MPAS
   #                    TIMER_LIB=gptl - Uses gptl for the timer interface instead of the native interface
   #                    TIMER_LIB=tau - Uses TAU for the timer interface instead of the native interface
   #    OPENMP=true   - builds and links with OpenMP flags. Default is to not use OpenMP.
   #    OPENACC=true  - builds and links with OpenACC flags. Default is to not use OpenACC.
   #    USE_PIO2=true - links with the PIO 2 library. Default is to use the PIO 1.x library.
   #    PRECISION=single - builds with default single-precision real kind. Default is to use double-precision.
   #    SHAREDLIB=true - generate position-independent code suitable for use in a shared library. Default is false.

   cd ${SCRIPTS}
   . ${SCRIPTS}/setenv.bash
   cd ${MONANDIR}

   rm -rf ${MONANDIR}/default_inputs/ ${MONANDIR}/src/core_atmosphere/physics/physics_wrf/files
   rm -f  ${MONANDIR}/stream_list.* ${MONANDIR}/streams.* ${MONANDIR}/namelist.* 
   rm -f  ${MONANDIR}/make*.output.atmosphere ${MONANDIR}/make*.output.init_atmosphere 
   rm -fr ${MONANDIR}/src/core_atmosphere/inc ${MONANDIR}/src/core_init_atmosphere/inc
   DATE_TIME_NOW=\$(date +"%Y%m%d%H%M%S")

   export NETCDF=\${NETCDFDIR}
   export PNETCDF=\${PNETCDFDIR}
   # PIO is not necessary for version 8.* If PIO is empty, MPAS Will use SMIOL
   #export PIO=\${PIODIR}
   export PIO=

   MAKE_OUT_FILE="make_\${DATE_TIME_NOW}_.output.atmosphere"

   make clean CORE=atmosphere
   make -j 8 ${MAKE_TARG} CORE=atmosphere ${DEBUG_ATMOS} OPENMP=true USE_PIO2=false PRECISION=single 2>&1 | tee \${MAKE_OUT_FILE}


   #CR: TODO: put verify here if executable was created ok
   mv ${MONANDIR}/atmosphere_model ${EXECS}
   mv ${MONANDIR}/build_tables ${EXECS}
   cp ${MONANDIR}/VERSION.txt ${EXECS}/MONAN-VERSION.txt
   cp ${MONANDIR}/GF_ConvPar_nml ${SCRIPTS}
   make clean CORE=atmosphere

   MAKE_OUT_FILE="make_\${DATE_TIME_NOW}_.output.init_atmosphere"

   make clean CORE=init_atmosphere
   make -j 8 ${MAKE_TARG2} CORE=init_atmosphere ${DEBUG_ATMOS} OPENMP=true USE_PIO2=false PRECISION=single 2>&1 | tee \${MAKE_OUT_FILE}

   mv ${MONANDIR}/init_atmosphere_model ${EXECS}
   make clean CORE=init_atmosphere


   if [[ -s "${EXECS}/init_atmosphere_model" ]] && [[ -e "${EXECS}/atmosphere_model" ]]; then
       echo ""
       echo -e "${GREEN}==>${NC} Files init_atmosphere_model and atmosphere_model generated Successfully in ${EXECS} !"
       echo
   else
       echo -e "${RED}==>${NC} !!! An error occurred during build. Check output"
       exit 1
   fi
EOF
#--- WARNING! Do not indent the EOF above, otherwise the heredoc will miss it.
 
chmod a+x make-all.sh

echo ""
echo -e  "${GREEN}==>${NC} Installing init_atmosphere_model and atmosphere_model...\n"
echo ""
. ${MONANDIR}/make-all.sh

case "${HOSTNAME}" in
ian)
#   echo "hostname=$HOSTNAME"
   export PATH=$NETCDF/bin:$PATH
   ;;
esac

# install convert_mpas
echo ""
echo -e  "${GREEN}==>${NC} Loading modules needed by convert_mpas...\n"

cd ${CONVERT_MPAS_DIR}
make clean
make  2>&1 | tee make.convert.output

#CR: TODO: put verify here if executable was created ok
mv ${CONVERT_MPAS_DIR}/convert_mpas ${EXECS}/
cp ${CONVERT_MPAS_DIR}/VERSION.txt ${EXECS}/CONVMPAS-VERSION.txt


if [[ -s "${EXECS}/convert_mpas" ]]
then
    echo ""
    echo -e "${GREEN}==>${NC} File convert_mpas generated Sucessfully in ${CONVERT_MPAS_DIR} and copied to ${EXECS} !"
    echo
else
    echo -e "${RED}==>${NC} !!! An error occurred during convert_mpas build. Check output"
    exit 1
fi
    
echo -e "\n$(basename "$0") completed successfully.\n"
