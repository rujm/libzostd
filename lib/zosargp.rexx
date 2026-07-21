/* REXX */
/*****************************************************************************/
/*                                                                           */
/* Copyright 2025 jam-ware                                                   */
/*                                                                           */
/*  Licensed under the Apache License, Version 2.0 (the "License");          */
/*  you may not use this file except in compliance with the License.         */
/*  You may obtain a copy of the License at                                  */
/*                                                                           */
/*     http://www.apache.org/licenses/LICENSE-2.0                            */
/*                                                                           */
/*  Unless required by applicable law or agreed to in writing,               */
/*  software distributed under the License is distributed on an              */
/*  "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND,             */
/*  either express or implied. See the License for the specific              */
/*  language governing permissions and limitations under the                 */
/*  License.                                                                 */
/*                                                                           */
/*---------------------------------------------------------------------------*/
/* Disclaimer of Warranties:                                                 */
/*                                                                           */
/*   The following enclosed code is NOT officially provided by               */
/*   IBM Corporation nor any subsidiary, and provides no warranty.           */
/*   This sample code is not part of any standard IBM product and            */
/*   is provided to you solely for the purpose of assisting you in           */
/*   the development of your applications on IBM platforms.                  */
/*   The code is provided "AS IS", without warranty of any kind.             */
/*   IBM shall not be liable for any damages arising out of your             */
/*   use of the sample code, even if they have been advised of               */
/*   the possibility of such damages.                                        */
/*                                                                           */
/*---------------------------------------------------------------------------*/
/* Program: zosargp                                         Date: 2026-02-12 */
/* Version: 1.5.0                                                            */
/* File: zosargp.rexx                                                        */
/* Author: jam-ware (devops@jam-ware.com)                                    */
/*                                                                           */
/* Purpose: z/OS REXX argument parsing library (TSO, ISPF, MVS, USS).        */
/*                                                                           */
/* Requires: global_vars.rexx — GLOBAL.RC_* constants must be defined.       */
/*           zoscore.rexx    — log_error() function must be available.       */
/*                                                                           */
/* Features: (Stable)                                                        */
/*   v1.5.0  (Current)                                                       */
/*     - Renamed zosargp; depends on zoscore log_error / GLOBAL.RC_*         */
/*   v1.3.0                                                                  */
/*     - Standardized syntax, format, and stylizations                       */
/*   v1.2.0                                                                  */
/*     - Updated help menu output and context                                */
/*     - Fixed various bugs to improve debugging output                      */
/*   v1.1.0                                                                  */
/*     - Enhanced error messages for various situations                      */
/*     - Improved quoted argument handling and unified parsing method        */
/*   v1.0.0                                                                  */
/*     - Comprehensive output debugging                                      */
/*     - Enable Cross-compatibility with TSO, ISPF, UNIX/OMVS (USS), MVS     */
/*     - Simple interface, standard across different environments            */
/*     - Escape sequence support (\n, \t, \\, \", \')                        */
/*     - Empty and whitespace-only argument handling                         */
/*                                                                           */
/* See the attached `README.md` file for this project for more information.  */
/*****************************************************************************/

/*===========================================================================*/
/* ARGPARSE LIBRARY                                                          */

/*---------------------------------------------------------------------------*/
/* Function: argparse_init                                                   */
/* Purpose: Initialize with maximum paranoia.                                */
/* Parameters: None                                                          */
/* Returns: 0 always                                                         */
/* Example: call argparse_init                                               */
/*---------------------------------------------------------------------------*/
argparse_init:
  /* COMPATIBILITY SWITCHES - Set to 'N' to disable features */
  ARGPARSE_ENABLE_VALIDATION = 'Y'     /* Input validation layer */
  ARGPARSE_CASE_SENSITIVE = 'N'        /* Case sensitive matching */

  /* 
   * Drop every stem so a stale value from a previous call (or a
   * previous program run, in a persistent REXX environment) can never
   * leak through and be mistaken for real option state. 
   */
  drop ARGPARSE_COUNT ARGPARSE_ERRORS
  drop ARGPARSE_SHORT. ARGPARSE_LONG. ARGPARSE_TYPE.
  drop ARGPARSE_VALUE. ARGPARSE_PROVIDED. ARGPARSE_HELP.
  drop ARGPARSE_REQUIRED. ARGPARSE_ERROR.
  drop i

  /* Force numeric initialization */
  ARGPARSE_COUNT = 0 + 0      /* Guaranteed numeric */
  ARGPARSE_ERRORS = 0 + 0     /* Guaranteed numeric */
  ARGPARSE_INITIALIZED = 'YES'

  /* Initialize arrays to known state */
  do i = 1 to 20
    ARGPARSE_SHORT.i = ''
    ARGPARSE_LONG.i = ''
    ARGPARSE_TYPE.i = ''
    ARGPARSE_VALUE.i = ''
    ARGPARSE_PROVIDED.i = 'N'
    ARGPARSE_REQUIRED.i = 'N'
    ARGPARSE_HELP.i = ''
    ARGPARSE_ERROR.i = ''
  end

  /* Set tail to prevent expansion */
  ARGPARSE_SHORT.0 = 0
  ARGPARSE_LONG.0 = 0
  ARGPARSE_TYPE.0 = 0
  ARGPARSE_VALUE.0 = 0
  ARGPARSE_PROVIDED.0 = 0
  ARGPARSE_REQUIRED.0 = 0
  ARGPARSE_HELP.0 = 0
  ARGPARSE_ERROR.0 = 0

  /* Add help option */
  call argparse_addoption 'h', 'help', 'FLAG', '', 'Show help', 'N'

  return GLOBAL.RC_SUCCESS

/*---------------------------------------------------------------------------*/
/* Function: argparse_addoption                                              */
/* Purpose: Add option with paranoid validation.                             */
/* Parameters: short, long, type, default, help, required                    */
/* Returns: Standard SUCCESS or ERROR return codes                           */
/* Example:                                                                  */
/*   rc = argparse_addoption('f', 'file', 'STRING','', 'Input file', 'Y')    */
/*---------------------------------------------------------------------------*/
argparse_addoption:
  parse arg short, long, type, default, help, required

  /* Paranoid state check */
  if ARGPARSE_INITIALIZED \= 'YES' then
  do
    call log_error 'ArgParse not initialized'
    return GLOBAL.RC_ERROR
  end

  /* Force numeric conversion for safety */
  current_count = ARGPARSE_COUNT + 0

  /* Validate inputs with extreme paranoia */
  if short = '' & long = '' then
  do
    call log_error 'Must specify short or long name'
    return GLOBAL.RC_INVALIDINPUT
  end

  if short \= '' then
  do
    if length(short) \= 1 then
    do
      call log_error 'Short name must be 1 character, got:' length(short)
      return GLOBAL.RC_ERROR
    end

    /* Check if it's actually a printable character */
    if \datatype(short, 'A') then
    do
      say 'Short name must be alphanumeric'
      return GLOBAL.RC_ERROR
    end
  end

  if long \= '' then
  do
    if length(long) < 1 | length(long) > 20 then
    do
      call log_error 'Long name must be 1-20 characters'
      return GLOBAL.RC_INVALIDINPUT
    end

    /* Validate long name characters */
    if verify(long, SAFE_OPT_CHARS) > 0 then
    do
      call log_error 'Invalid characters in long name'
      return GLOBAL.RC_INVALIDINPUT
    end
  end

  /* Validate type with explicit list */
  select
    when type = 'FLAG' then nop
    when type = 'STRING' then nop
    when type = 'INTEGER' then nop
    otherwise do
      call log_error 'Type must be FLAG, STRING, or INTEGER'
      return GLOBAL.RC_INVALIDINPUT
    end
  end

  /* Validate required flag */
  if required \= 'Y' & required \= 'N' then
  do
    call log_error 'Required must be Y or N'
    return GLOBAL.RC_INVALIDINPUT
  end

  /* Check capacity */
  if current_count >= 19 then
  do
    call log_error 'Maximum 19 options supported'
    return GLOBAL.RC_INVALIDINPUT
  end

  /* Check for duplicates with paranoid loop */
  drop i
  do i = 1 to current_count
    if short \= '' & ARGPARSE_SHORT.i = short then
    do
      call log_error 'Duplicate short option:' short
      return GLOBAL.RC_INVALIDINPUT
    end

    if long \= '' & ARGPARSE_LONG.i = long then
    do
      call log_error 'Duplicate long option:' long
      return GLOBAL.RC_INVALIDINPUT
    end
  end

  /* Add option with paranoid assignment */
  ARGPARSE_COUNT = current_count + 1
  new_index = ARGPARSE_COUNT + 0  /* Force numeric */

  ARGPARSE_SHORT.new_index = short
  ARGPARSE_LONG.new_index = long
  ARGPARSE_TYPE.new_index = type
  ARGPARSE_VALUE.new_index = default
  ARGPARSE_PROVIDED.new_index = 'N'
  /* This was the actual bug: `required` was validated above (rejected
     if it wasn't 'Y' or 'N') but never stored anywhere, so
     argparse_checkrequired()'s ARGPARSE_REQUIRED.i lookup always hit
     an uninitialized stem element instead of the caller's real value
     - silently disabling required-option enforcement entirely. */
  ARGPARSE_REQUIRED.new_index = required
  ARGPARSE_HELP.new_index = help

  return GLOBAL.RC_SUCCESS

/*---------------------------------------------------------------------------*/
/* Function: argparse_parse                                                  */
/* Purpose: Parse arguments with simple logic.                               */
/* Parameters: args - Argument string                                        */
/* Returns: Number of errors (guaranteed numeric)                            */
/* Example: error_count = argparse_parse('file=test.txt verbose')            */
/*---------------------------------------------------------------------------*/
argparse_parse:
  parse arg args

  /* Reset error count paranoidly */
  ARGPARSE_ERRORS = 0 + 0

  /* Handle empty input */
  if args = '' | args = ' ' then
  do
    call argparse_checkrequired
    return ARGPARSE_ERRORS + 0
  end

  /* Optional input validation */
  if argparse_validateinput(args) \= 0 then return ARGPARSE_ERRORS + 0

  /* Walk the argument string one space-delimited token at a time,
     handing each non-empty token off to argparse_processarg below. */
  remaining = strip(args)

  do while remaining \= ''
    /* Extract next argument */
    space_pos = pos(' ', remaining)
    if space_pos = 0 then
    do
      current_arg = remaining
      remaining = ''
    end
    else
    do
      current_arg = strip(left(remaining, space_pos - 1))
      remaining = strip(substr(remaining, space_pos + 1))
    end

    /* Process non-empty arguments */
    if current_arg \= '' then
    do
      call argparse_processarg current_arg
    end
  end

  /* Check required options */
  call argparse_checkrequired

  return ARGPARSE_ERRORS + 0

/*---------------------------------------------------------------------------*/
/* Function: argparse_processarg                                             */
/* Purpose: Process single argument.                                         */
/* Parameters: arg - Single argument                                         */
/* Returns: None (updates global state)                                      */
/* Example: call argparse_processarg 'file=test.txt'                         */
/*---------------------------------------------------------------------------*/
argparse_processarg:
  parse arg arg

  /* Paranoid input validation */
  if arg = '' then return
  if length(arg) > 100 then
  do
    call argparse_adderror 'Argument too long (>100 chars)'
    return
  end

  /* Remove prefixes paranoidly */
  clean_arg = arg
  if length(clean_arg) >= 2 & substr(clean_arg, 1, 2) = '--' then
  do
    clean_arg = substr(clean_arg, 3)
  end
  else
  do
    if length(clean_arg) >= 1 & substr(clean_arg, 1, 1) = '-' then
    do
      clean_arg = substr(clean_arg, 2)
    end
  end

  /* Handle help with case-insensitive comparison */
  clean_arg_upper = translate(clean_arg)
  if clean_arg_upper = 'HELP' | clean_arg_upper = 'H' then
  do
    call argparse_showhelp
    exit GLOBAL.RC_SUCCESS
  end

  /* Split on = paranoidly */
  eq_pos = pos('=', clean_arg)
  if eq_pos > 0 then
  do
    if eq_pos = 1 then
    do
      call argparse_adderror 'Empty option name before ='
      return
    end
    opt_name = left(clean_arg, eq_pos - 1)
    opt_value = substr(clean_arg, eq_pos + 1)
  end
  else
  do
    opt_name = clean_arg
    opt_value = 'Y'
  end

  /* Validate option name */
  if opt_name = '' then
  do
    call argparse_adderror 'Empty option name'
    return
  end

  /* Case-insensitive option matching */
  found_index = 0
  current_count = ARGPARSE_COUNT + 0
  opt_name_upper = translate(opt_name)

  do i = 1 to current_count
    short_upper = translate(ARGPARSE_SHORT.i)
    long_upper = translate(ARGPARSE_LONG.i)

    if short_upper = opt_name_upper | long_upper = opt_name_upper then
    do
      found_index = i + 0  /* Force numeric */
      leave
    end
  end

  if found_index = 0 then
  do
    call argparse_adderror 'Unknown option:' opt_name
    return
  end

  /* Validate value based on type */
  option_type = ARGPARSE_TYPE.found_index
  select
    when option_type = 'FLAG' then
    do
      /* Flags don't need values, but accept Y/N */
      if opt_value \= 'Y' & opt_value \= 'N' & opt_value \= '' then
      do
        opt_value = 'Y'  /* Default for flags */
      end
    end

    when option_type = 'INTEGER' then
    do
      if opt_value = '' then
      do
        call argparse_adderror 'Option' opt_name 'requires integer value'
        return
      end

      if \datatype(opt_value, 'W') then
      do
        call argparse_adderror 'Invalid integer for' opt_name':' opt_value
        return
      end

      /* Check reasonable range */
      if opt_value < -999999 | opt_value > 999999 then
      do
        call argparse_adderror 'Integer out of range for' opt_name':' opt_value
        return
      end
    end

    when option_type = 'STRING' then
    do
      /* Strings are always valid, but check length */
      if length(opt_value) > 200 then
      do
        call argparse_adderror 'String too long for' opt_name '(>200 chars)'
        return
      end
    end

    otherwise
    do
      call argparse_adderror 'Internal error: unknown type' option_type
      return
    end
  end

  /* Set value paranoidly */
  ARGPARSE_VALUE.found_index = opt_value
  ARGPARSE_PROVIDED.found_index = 'Y'

  return

/*---------------------------------------------------------------------------*/
/* Function: argparse_showhelp                                               */
/* Purpose: Display help with paranoid safety.                               */
/* Parameters: None                                                          */
/* Returns: Standard SUCCESS or ERROR return codes                           */
/* Example: call argparse_showhelp                                           */
/*---------------------------------------------------------------------------*/
argparse_showhelp:
  if PROGRAM_NAME = 'PROGRAM_NAME' | PROGRAM_NAME = '' then
  do
    call log_error 'Program name is not defined - help menu unavailable'
    return GLOBAL.RC_ERROR
  end

  PROGRAM_NAME_LOWERCASE = translate(PROGRAM_NAME, ,
                                     GLOBAL.CHARS_LOWERCASE, ,
                                     GLOBAL.CHARS_UPPERCASE)

  say 'Usage:' PROGRAM_NAME '[options]'
  say ''

  if PROGRAM_DESC = 'PROGRAM_DESC' | PROGRAM_DESC = '' then
  do
    nop
  end
  else
  do
    say 'Description:' PROGRAM_DESC
    say ''
  end

  /* Paranoid help display */
  current_count = ARGPARSE_COUNT + 0
  if current_count = 0 then
  do
    say '  No options defined'
    return GLOBAL.RC_SUCCESS
  end

  drop i
  do i = 1 to current_count
    /* Build option line paranoidly */
    opt_line = '  '

    /* Add short option if exists */
    if ARGPARSE_SHORT.i \= '' then
    do
      opt_line = opt_line || '-' || ARGPARSE_SHORT.i
    end

    /* Add comma if both short and long exist */
    if ARGPARSE_SHORT.i \= '' & ARGPARSE_LONG.i \= '' then
    do
      opt_line = opt_line || ', '
    end

    /* Add long option if exists */
    if ARGPARSE_LONG.i \= '' then
    do
      opt_line = opt_line || '--' || ARGPARSE_LONG.i
    end

    /* Add =VALUE for non-flags */
    if ARGPARSE_TYPE.i \= 'FLAG' then
    do
      opt_line = opt_line || '=VALUE'
    end

    /* Ensure line isn't too long */
    if length(opt_line) > 20 then
    do
      opt_line = left(opt_line, 17) || '...'
    end

    /* Display with help text */
    help_text = ARGPARSE_HELP.i
    if help_text = '' then help_text = '(no description)'

    say left(opt_line, 20) help_text
  end

  /* Edit and change HELP examples as necessary */
  say ''
  say 'Examples:'
  say '  USS:  ./'PROGRAM_NAME_LOWERCASE'.rexx --help'
  say '        ./'PROGRAM_NAME_LOWERCASE'.rexx --verbose',
      '--file=input.txt --count=500'

  say '        ./'PROGRAM_NAME_LOWERCASE'.rexx --debug',
      '--format=JSON --message="test"'

  say ''

  /* TSO, ISPF, MVS examples */
  say "  TSO:  EXEC 'YOUR.REXX.LIB("PROGRAM_NAME")' 'HELP'"
  say "        EXEC 'YOUR.REXX.LIB("PROGRAM_NAME")' 'VERBOSE",
      "FILE=input.txt'"

  say "        EXEC 'YOUR.REXX.LIB("PROGRAM_NAME")' 'DEBUG FORMAT=JSON'"
  say ''
  say 'Syntax Guide: (universal)'
  say '  TSO | ISPF | MVS:'
  say '      'PROGRAM_NAME' O=value'
  say '      'PROGRAM_NAME' OPTION=value'
  say ''
  say '  UNIX | OMVS | BPXUNIX: (POSIX)'
  say '      'PROGRAM_NAME_LOWERCASE' -o=value'
  say '      'PROGRAM_NAME_LOWERCASE' --option=value'
  say ''

  return GLOBAL.RC_SUCCESS

/*---------------------------------------------------------------------------*/
/* Function: argparse_getvalue                                               */
/* Purpose: Get option value with paranoid safety.                           */
/* Parameters: name - Option name (short or long)                            */
/* Returns: Value or empty string                                            */
/* Example: filename = argparse_getvalue('file')                             */
/*---------------------------------------------------------------------------*/
argparse_getvalue:
  parse arg name

  /* Paranoid input validation */
  if name = '' then return ''

  /* Search with paranoid bounds */
  current_count = ARGPARSE_COUNT + 0
  if current_count = 0 then return ''

  do i = 1 to current_count
    if ARGPARSE_SHORT.i = name | ARGPARSE_LONG.i = name then
    do
      return ARGPARSE_VALUE.i
    end
  end

  return ''

/*---------------------------------------------------------------------------*/
/* Function: argparse_isprovided                                             */
/* Purpose: Check if option was provided with paranoid safety.               */
/* Parameters: name - Option name                                            */
/* Returns: (BOOL) 1 if provided, 0 if not                                   */
/* Example: if argparse_isprovided('verbose') then...                        */
/*---------------------------------------------------------------------------*/
argparse_isprovided:
  parse arg name

  /* Paranoid input validation */
  if name = '' then return 0

  /* Search with paranoid bounds */
  current_count = ARGPARSE_COUNT + 0
  if current_count = 0 then return 0

  drop i
  do i = 1 to current_count
    if ARGPARSE_SHORT.i = name | ARGPARSE_LONG.i = name then
    do
      if ARGPARSE_PROVIDED.i = 'Y' then return 1
      else return 0
    end
  end

  return 0

/*---------------------------------------------------------------------------*/
/* Function: argparse_geterrors                                              */
/* Purpose: Display errors with paranoid safety.                             */
/* Parameters: None                                                          */
/* Returns: Error count (guaranteed numeric)                                 */
/* Example: error_count = argparse_geterrors()                               */
/*---------------------------------------------------------------------------*/
argparse_geterrors:
  /* Paranoid error count handling */
  current_errors = ARGPARSE_ERRORS + 0

  if current_errors = 0 then return 0

  say 'Argument parsing errors:'

  do i = 1 to current_errors
    if ARGPARSE_ERROR.i \= '' then call log_error ARGPARSE_ERROR.i
  end

  say ''
  say 'Hints:'
  say '  - Use format: option=value'
  say '  - Use --help to see all options'
  say '  - Quote values with spaces: option="value with spaces"'

  return current_errors

/*---------------------------------------------------------------------------*/
/* Function: argparse_cleanup                                                */
/* Purpose: Clean up all data with paranoid thoroughness.                    */
/* Parameters: None                                                          */
/* Returns: 0 always                                                         */
/* Example: call argparse_cleanup                                            */
/*---------------------------------------------------------------------------*/
argparse_cleanup:
  /* Paranoid cleanup */
  drop ARGPARSE_COUNT ARGPARSE_ERRORS ARGPARSE_INITIALIZED
  drop ARGPARSE_SHORT. ARGPARSE_LONG. ARGPARSE_TYPE.
  drop ARGPARSE_VALUE. ARGPARSE_PROVIDED. ARGPARSE_HELP.
  drop ARGPARSE_REQUIRED. ARGPARSE_ERROR.

  return GLOBAL.RC_SUCCESS

/*___________________________________________________________________________*/
/*                                                                           */
/* @Class: INTERNAL HELPER FUNCTIONS                                         */
/*___________________________________________________________________________*/

/*---------------------------------------------------------------------------*/
/* Function: argparse_checkrequired                                          */
/* Purpose: Check required options with paranoid validation.                 */
/* Parameters: None                                                          */
/* Returns: None (adds errors if needed)                                     */
/* Example: call argparse_checkrequired                                      */
/*---------------------------------------------------------------------------*/
argparse_checkrequired:
  /* Paranoid required checking */
  current_count = ARGPARSE_COUNT + 0
  if current_count = 0 then return

  drop i
  do i = 1 to current_count
    /* Check if this option is required but not provided */
    if ARGPARSE_REQUIRED.i = 'Y' & ARGPARSE_PROVIDED.i \= 'Y' then
    do
      /* Build descriptive name */
      opt_name = ARGPARSE_LONG.i
      if opt_name = '' then opt_name = ARGPARSE_SHORT.i
      if opt_name = '' then opt_name = 'option' i

      call argparse_adderror 'Required option missing:' opt_name
    end
  end

  return

/*---------------------------------------------------------------------------*/
/* Function: argparse_adderror                                               */
/* Purpose: Add error message with paranoid validation.                      */
/* Parameters: msg - Error message                                           */
/* Returns: None                                                             */
/* Example: call argparse_adderror 'Something went wrong'                    */
/*---------------------------------------------------------------------------*/
argparse_adderror:
  parse arg msg

  /* Paranoid error handling */
  if msg = '' then msg = 'Unknown error'

  /* Truncate extremely long messages */
  if length(msg) > 100 then msg = left(msg, 97) || '...'

  /* Ensure we don't exceed error array bounds */
  current_errors = ARGPARSE_ERRORS + 0

  /* Don't add more errors, we're already in trouble */
  if current_errors >= 10 then return

  /* Add error */
  ARGPARSE_ERRORS = current_errors + 1
  ARGPARSE_ERROR.ARGPARSE_ERRORS = msg

  return

/*---------------------------------------------------------------------------*/
/* Function: argparse_validateinput                                          */
/* Purpose: Optional input validation layer (easily removable).              */
/* Parameters: input - Raw input string to validate                          */
/* Returns: Standard SUCCESS or ERROR return codes                           */
/* Example: if argparse_validateinput(args) \= 0 then return 8               */
/*---------------------------------------------------------------------------*/
argparse_validateinput:
  parse arg input

  /* SAFETY SWITCH: Set to 'N' to disable all validation */
  ARGPARSE_ENABLE_VALIDATION = 'Y'
  if ARGPARSE_ENABLE_VALIDATION \= 'Y' then return 0

  /* Basic length validation */
  if length(input) > 500 then
  do
    call argparse_adderror 'Command line too long (>500 chars)'
    return GLOBAL.RC_INVALIDINPUT
  end

  /* Detect potential basic injection patterns */
  if pos('$(', input) > 0 then
  do
    call argparse_adderror 'Potentially unsafe characters detected'
    return GLOBAL.RC_INVALIDINPUT
  end

  /* Check for excessive special characters */
  special_count = 0

  drop i
  do i = 1 to length(input)
    char = substr(input, i, 1)
    if \datatype(char, 'A') & ,
       char \= '=' & ,
       char \= '-' & ,
       char \= ' ' & ,
       char \= '.' then
    do
      special_count = special_count + 1
    end
  end

  if special_count > length(input) / 4 then
  do
    call argparse_adderror 'Too many special characters in input'
    return GLOBAL.RC_INVALIDINPUT
  end

  return GLOBAL.RC_SUCCESS

/*   END OF LIBRARY: ZOSARGP                                                 */
/*===========================================================================*/
