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
/* Program: global_vars                                     Date: 2026-02-12 */
/* Version: 1.5.0                                                            */
/* File: global_vars.rexx                                                    */
/* Author: jam-ware (devops@jam-ware.com)                                    */
/*                                                                           */
/* Purpose: Shared global constants, return codes, limits, and character     */
/*          validation sets used by all rexx-libzostd library components.    */
/*                                                                           */
/* Usage:   Include at the top of your consumer script, before any calls to  */
/*          zoscore or zosargp functions. Extend as needed for your own      */
/*          program-specific constants.                                      */
/*                                                                           */
/* See the attached `README.md` file for this project for more information.  */
/*****************************************************************************/

/* Standard return codes */
GLOBAL.RC_SUCCESS = 0
GLOBAL.RC_ERROR = 8
GLOBAL.RC_NOTFOUND = 16
GLOBAL.RC_INVALIDINPUT = 12
GLOBAL.RC_TIMEOUT = 4

/* Security limits */
GLOBAL.LIMITS_MAX_DATASET_NAME_LEN = 44
GLOBAL.LIMITS_MAX_USERID_LEN = 8
GLOBAL.LIMITS_MAX_DEBUG_FLAG_LEN = 10
GLOBAL.LIMITS_MAX_PARSE_SOURCE_LEN = 1024
GLOBAL.LIMITS_MAX_COMMAND_OUTPUT_LINES = 1000
GLOBAL.LIMITS_MAX_STRING_LEN = 255
GLOBAL.LIMITS_MAX_LOOP_ITERATIONS = 10000

/* Timing constants */
GLOBAL.LIMITS_MAX_SLEEP_SECS = 3600
GLOBAL.LIMITS_MIN_SLEEP_SECS = 1
GLOBAL.LIMITS_DEFAULT_SLEEP_SECS = 5
GLOBAL.LIMITS_DEFAULT_WAIT_TIME = 60
GLOBAL.LIMITS_SLEEP_INTERVAL = 10
GLOBAL.LIMITS_MAX_WAIT_TIME = 86400
GLOBAL.LIMITS_MIN_WAIT_TIME = 1

/* Character validation sets */
GLOBAL.CHARS_SAFE_DATASET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.@#$()'
GLOBAL.CHARS_SAFE_USERID = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#$'
GLOBAL.CHARS_SAFE_DEBUG = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
GLOBAL.CHARS_UPPERCASE = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
GLOBAL.CHARS_LOWERCASE = 'abcdefghijklmnopqrstuvwxyz'

/* Aliases for backwards compatibility */
SAFE_DATASET_CHARS = GLOBAL.CHARS_SAFE_DATASET
SAFE_USERID_CHARS = GLOBAL.CHARS_SAFE_USERID
SAFE_DEBUG_CHARS = GLOBAL.CHARS_SAFE_DEBUG

/* Valid characters for argument option names (used by zosargp) */
SAFE_OPT_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
SAFE_OPT_CHARS = SAFE_OPT_CHARS || 'abcdefghijklmnopqrstuvwxyz'
SAFE_OPT_CHARS = SAFE_OPT_CHARS || '0123456789-_'

/* PROGRAM MODE FLAGS */
/* Override these in your consumer script after including global_vars.rexx */
DEBUG = 0 + 0
VERBOSE = 0 + 0
