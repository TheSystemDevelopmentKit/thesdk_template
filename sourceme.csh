#Check for simulator setups
if ( `where use` == "" ) then
    echo "You have to set the simulator paths in the sourceme script"
else
    # This is AaltoUniversity  specific way to set paths
    # Set paths for Mentor programs (Eldo, Questasim)
use advms_17.1
# Set paths for Cadence programs (Spectre)
use icadv123
use xcelium21
use ngspice
use icarus
use oss-cad-suite
setenv PATH /opt/rh/gcc-toolset-16/root/usr/bin:${PATH}
endif

#Set module thesdk to PYTHONPATH
set called=($_)
set scriptfp=`readlink -f $called[2]`
set scriptdir=`dirname $scriptfp`

########################################################################
# Environment provisioning with uv
# TheSyDeKick defines the environment as the local virtual environment
# ./.venv. If uv is available, (re)sync it here; the .venv activation
# block below then takes it into use in this shell.
# pyproject.toml is the master source of dependencies; the pip-compatible
# requirements.txt at the repo root is regenerated here as a legacy export.
########################################################################
if ( `where uv` != "" ) then
    if ( -f ${scriptdir}/uv.lock ) then
        ( cd ${scriptdir} && uv sync --frozen )
        if ( $status != 0 ) then
            echo "WARNING: 'uv sync --frozen' failed in ${scriptdir}"
        endif
    else
        # Missing lockfile is normal, not an error
        echo "INFO: No uv.lock found. Resolving dependencies from pyproject.toml."
        echo "      A lockfile will be created. Commit it once you want to pin the exact versions."
        ( cd ${scriptdir} && uv sync )
        if ( $status != 0 ) then
            echo "WARNING: 'uv sync' failed in ${scriptdir}"
        endif
    endif

    # Regenerate the pip-compatible requirements.txt from pyproject.toml
    # (pyproject.toml is the master source; this file is only a legacy export).
    ( cd ${scriptdir} && uv export --format requirements-txt --no-hashes > requirements.txt )
    if ( $status != 0 ) then
        echo "WARNING: 'uv export' failed - requirements.txt not regenerated."
    endif
else
    echo "INFO: uv not found - skipping environment setup."
    echo "      Install uv (https://docs.astral.sh/uv/) to let TheSyDeKick manage .venv automatically,"
    echo "      or use ./pip3userinstall.sh (legacy)."
endif

if ( ! $?PYTHONPATH ) then
    setenv PYTHONPATH $scriptdir/Entities
    foreach package ( `cat .gitmodules | sed -n '/^\[submodule\s*"Entities/p' | sed 's/\(\[submodule\s*"\)\(Entities.*\)\(\s*"\]\)/\2/g'` )
        setenv PYTHONPATH ${scriptdir}/${package}:${PYTHONPATH}
    end
else
    setenv PYTHONPATH $scriptdir/Entities:${PYTHONPATH}
    foreach package ( `cat .gitmodules | sed -n '/^\[submodule\s*"Entities/p' | sed 's/\(\[submodule\s*"\)\(Entities.*\)\(\s*"\]\)/\2/g'` )
        setenv PYTHONPATH ${scriptdir}/${package}:${PYTHONPATH}
    end
endif

if ( -d $scriptdir/.venv ) then
    echo "Found the default virtual environment at .venv. Sourcing the activation script ./.venv/bin/activate.csh."
    source  $scriptdir/.venv/bin/activate.csh && echo "Virtual environmetn activated. Deactivate with 'deactivate'".
else
    if ( -d ${HOME}/.local/bin && "${PATH}" !~ *"${HOME}/.local/bin"* ) then
        echo "Adding \${HOME}/.local/bin to path for user specific python installations"
        setenv PATH ${HOME}/.local/bin:${PATH}
    else
        echo "${HOME}/.local/bin already in path"
    endif
endif

unset called
unset scriptfp
unset scriptdir


