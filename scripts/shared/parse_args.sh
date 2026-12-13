#!/usr/bin/env bash

# Source this file and declare the result variables in the calling function:
#   local -a options=("v|verbose" "r|retry:int" "t|timeout:float" "o|output:file" "|backup-dir:dir" "u|user:str")
#   local -a args=()
#   local verbose retry timeout output backup_dir user
#   parse_args options "$@" || return 1
# A bare colon is shorthand for :str. Both accept an explicit empty string.
# Numbers allow a sign. Floats also accept decimal and exponent notation.
# Paths must be nonempty. The caller checks existence, file kind and numeric ranges.
# Flags default to false, values to empty. Validation preserves the original text.
# The last occurrence wins. Positional arguments are returned in args.
_parse_args_validate() {
  local key="$1" type="$2" value="$3"
  case "$type" in
    int)
      if [[ ! $value =~ ^[+-]?[0-9]+$ ]]; then
        printf 'Expected an integer for %s\n' "$key" >&2
        return 1
      fi
      ;;
    float)
      if [[ ! $value =~ ^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]+)?$ ]]; then
        printf 'Expected a number for %s\n' "$key" >&2
        return 1
      fi
      ;;
    file|dir)
      if [[ -z $value ]]; then
        printf 'Expected a nonempty path for %s\n' "$key" >&2
        return 1
      elif [[ $value == -?* ]]; then
        printf 'Warning: path %s for %s looks like an option.\n' "$value" "$key" >&2
      fi
      ;;
  esac
  return 0
}

parse_args() {
  local _pa_array _pa_ref _pa_spec _pa_short _pa_long _pa_name _pa_default
  local _pa_token _pa_key _pa_rest _pa_value _pa_i
  local _pa_pattern='^([a-zA-Z0-9])?\|[a-z][a-z0-9]*(-[a-z0-9]+)*(:(str|int|float|file|dir)?)?$'
  local -a _pa_specs=() _pa_keys=() _pa_names=() _pa_types=()

  if [[ ! ${1:-} =~ ^[a-zA-Z_][a-zA-Z_0-9]*$ ]]; then
    printf '%s\n' 'Usage: parse_args OPTIONS_ARRAY [ARG ...]' >&2
    return 1
  fi
  # Bash 3.2 supports indirect expansion and printf -v, without namerefs or eval.
  _pa_array=$1
  if [[ $_pa_array == args || $_pa_array == _pa_* ]] || ! declare -p "$_pa_array" &>/dev/null; then
    printf 'Invalid options array: %s\n' "$_pa_array" >&2
    return 1
  fi
  _pa_ref="$_pa_array[@]"
  _pa_specs=("${!_pa_ref}")
  shift
  for _pa_spec in "${_pa_specs[@]}"; do
    if [[ ! $_pa_spec =~ $_pa_pattern ]]; then
      printf 'Invalid option definition: %s\n' "$_pa_spec" >&2
      return 1
    fi
    _pa_short=${_pa_spec%%|*}
    _pa_long=${_pa_spec#*|}
    _pa_long=${_pa_long%%:*}
    _pa_name=${_pa_long//-/_}
    if [[ $_pa_name == args || $_pa_name == "$_pa_array" ]]; then
      printf 'Reserved option name: %s\n' "$_pa_long" >&2
      return 1
    fi
    for ((_pa_i = 0; _pa_i < ${#_pa_names[@]}; _pa_i++)); do
      if [[ ${_pa_names[_pa_i]} == "$_pa_name" ||
            ( -n $_pa_short && ${_pa_keys[_pa_i]} == "$_pa_short" ) ]]; then
        printf 'Duplicate option definition: %s\n' "$_pa_spec" >&2
        return 1
      fi
    done
    _pa_keys+=("$_pa_short")
    _pa_names+=("$_pa_name")
    if [[ $_pa_spec == *:* ]]; then
      _pa_types+=("${_pa_spec#*:}")
      _pa_default=""
    else
      _pa_types+=(flag)
      _pa_default=false
    fi
    printf -v "$_pa_name" '%s' "$_pa_default" || return 1
  done

  args=()
  while (( $# )); do
    _pa_token=$1
    shift
    case "$_pa_token" in
      --) args+=("$@"); break ;;
      --?*) _pa_rest=${_pa_token%%=*} ;;
      -?*) _pa_rest=${_pa_token#-} ;;
      *) args+=("$_pa_token"); continue ;;
    esac

    while [[ -n $_pa_rest ]]; do
      if [[ $_pa_token == --* ]]; then
        _pa_key=$_pa_rest
        _pa_rest=""
      else
        _pa_key="-${_pa_rest:0:1}"
        _pa_rest=${_pa_rest:1}
      fi
      for ((_pa_i = 0; _pa_i < ${#_pa_names[@]}; _pa_i++)); do
        _pa_name=${_pa_names[_pa_i]}
        if [[ $_pa_key == "--${_pa_name//_/-}" ||
              ( -n ${_pa_keys[_pa_i]} && $_pa_key == "-${_pa_keys[_pa_i]}" ) ]]; then
          break
        fi
      done
      if (( _pa_i == ${#_pa_names[@]} )); then
        printf 'Unknown option: %s\n' "$_pa_key" >&2
        return 1
      fi

      if [[ ${_pa_types[_pa_i]} == flag ]]; then
        if [[ $_pa_token == --*=* ]]; then
          printf 'Option does not accept a value: %s\n' "$_pa_key" >&2
          return 1
        fi
        _pa_value=true
      elif [[ $_pa_token == --*=* ]]; then
        _pa_value=${_pa_token#*=}
      elif [[ -n $_pa_rest ]]; then
        _pa_value=$_pa_rest
        _pa_rest=""
      elif (( $# )); then
        _pa_value=$1
        shift
      else
        printf 'Missing value for option: %s\n' "$_pa_key" >&2
        return 1
      fi
      _parse_args_validate "$_pa_key" "${_pa_types[_pa_i]}" "$_pa_value" || return 1
      printf -v "$_pa_name" '%s' "$_pa_value" || return 1
    done
  done
  return 0
}
