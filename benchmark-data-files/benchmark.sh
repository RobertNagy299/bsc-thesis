#!/bin/bash

set -euo pipefail

############################################
# CONFIG
############################################

POSTGRES_DB="mydb"
POSTGRES_USER="$(whoami)"
SQLITE_DB="sqlite.db"
MY_ENGINE="./MainApp --silent"

RESULTS_DIR="benchmark-results"
SCRIPT_DIR="test-scripts"
# vmtuoch setup
FILES_TO_TOUCH="$SCRIPT_DIR/postgres/*.sql $SCRIPT_DIR/sqlite/*.sql $SCRIPT_DIR/minisql/*.sql users*.csv"

RUNS=25
WARMUP=3

############################################
# SETUP
############################################

mkdir -p "$RESULTS_DIR"

echo "=== Benchmark started ==="

############################################
# CORE EXECUTION
############################################

run_cmd_postgres() {
    local script=$1
    echo "psql -d $POSTGRES_DB -q -f $SCRIPT_DIR/postgres/$script > /dev/null"
}


run_cmd_sqlite() {
    local script=$1
    echo "(echo 'PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF; PRAGMA temp_store=MEMORY;'; \
     cat $SCRIPT_DIR/sqlite/$script) | sqlite3 -batch -noheader $SQLITE_DB > /dev/null"
}

run_cmd_minisql() {
    local script=$1
    echo "$MY_ENGINE < $SCRIPT_DIR/minisql/$script > /dev/null"
}

setup_vmtouch() {
  echo "Pre-warming and locking test scripts into RAM..."
  # -v: verbose, -t: touch, -l: lock, -d: daemonize
  vmtouch -vtld $FILES_TO_TOUCH
}

run_dataset_group() {
    local size=$1  # 10k / 100k / 1mil

    echo "========================================"
    echo "DATASET: $size"
    echo "========================================"

    # IMPORT (this resets table)
    run_benchmark "import_${size}" "import-${size}.sql"

    # SELECT batch
    run_benchmark "select_batch_${size}" "select-batch-${size}.sql"

    # RANGE SELECT
    run_benchmark "range_select_${size}" "range-select-last-100-${size}.sql"

    # UPDATE
    run_benchmark "update_50percent_${size}" "update-50percent.sql"
}

############################################
# GENERIC BENCHMARK (no reset needed)
############################################

run_benchmark() {
  
    local name=$1
    local script=$2

    echo "----------------------------------------"
    echo "Running: $name"
    echo "----------------------------------------"

    hyperfine --show-output \
        --runs $RUNS \
        --warmup $WARMUP \
        --export-csv "$RESULTS_DIR/${name}.csv" \
        \
        "$(run_cmd_postgres $script)" \
        \
        "$(run_cmd_sqlite $script)" \
        \
        "$(run_cmd_minisql $script)"
}

############################################
# BENCHMARK WITH RESET (IMPORT + ACTION)
############################################
run_benchmark_with_reset() {
    local name=$1
    local imp=$2
    local act=$3

    echo "----------------------------------------"
    echo "Running (with reset): $name"
    echo "----------------------------------------"

    hyperfine --show-output \
        --runs $RUNS --warmup $WARMUP \
        --export-csv "$RESULTS_DIR/${name}.csv" \
        --command-name "Postgres" \
          "cat $SCRIPT_DIR/postgres/$imp $SCRIPT_DIR/postgres/$act | psql -d $POSTGRES_DB -q > /dev/null 2>&1" \
        --command-name "SQLite" \
          "rm -f $SQLITE_DB && (echo 'PRAGMA journal_mode=OFF; PRAGMA synchronous=OFF; PRAGMA temp_store=MEMORY;'; echo '.read $SCRIPT_DIR/sqlite/$imp'; echo '.read $SCRIPT_DIR/sqlite/$act') | sqlite3 -batch -noheader $SQLITE_DB > /dev/null 2>&1" \
        --command-name "Minisql" \
          "cat $SCRIPT_DIR/minisql/$imp $SCRIPT_DIR/minisql/$act | $MY_ENGINE > /dev/null 2>&1"
}

############################################
# BENCHMARKS
############################################

setup_vmtouch

run_dataset_group "10k"
run_dataset_group "100k"
run_dataset_group "1mil"

# DELETE tests (still need reset)

# 10k delete benchmarks
run_benchmark_with_reset "delete_batch_10k" "import-10k.sql" "delete-batch-10k.sql"
run_benchmark_with_reset "delete_33percent" "import-10k.sql" "delete-33percent.sql"
run_benchmark_with_reset "delete_67percent" "import-10k.sql" "delete-67percent.sql"
run_benchmark_with_reset "delete_all" "import-10k.sql" "delete-all.sql"

# 100k delete benchmarks
run_benchmark_with_reset "delete_batch_100k" "import-100k.sql" "delete-batch-100k.sql"
run_benchmark_with_reset "delete_33percent" "import-100k.sql" "delete-33percent.sql"
run_benchmark_with_reset "delete_67percent" "import-100k.sql" "delete-67percent.sql"
run_benchmark_with_reset "delete_all" "import-100k.sql" "delete-all.sql"

# 1 mil delete benchmarks
# run_benchmark_with_reset "delete_batch_1mil" "import-1mil.sql" "delete-batch-1mil.sql"
# run_benchmark_with_reset "delete_33percent" "import-1mil.sql" "delete-33percent.sql"
# run_benchmark_with_reset "delete_67percent" "import-1mil.sql" "delete-67percent.sql"
# run_benchmark_with_reset "delete_all" "import-1mil.sql" "delete-all.sql"


############################################
# DONE
############################################

echo "=== Benchmark completed ==="
echo "Results stored in: $RESULTS_DIR"

# At the very end of the script (CLEANUP)
# Kill the vmtouch daemon to unlock the memory
pkill vmtouch
