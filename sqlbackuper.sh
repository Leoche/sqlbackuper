#!/usr/bin/env bash
set -e
set -o pipefail

# --- Configuration MySQL ---
MYSQL_HOST="${MYSQL_HOST:-127.0.0.1}"
MYSQL_DATABASE="${MYSQL_DATABASE:-}"
MYSQL_USER="${MYSQL_USER:-}"
MYSQL_PASSWORD="${MYSQL_PASSWORD:-}"

# --- Racine des sauvegardes (sous-dossiers: hours, days, week) ---
BACKUP_ROOT="${BACKUP_ROOT:-backups}"

HOURS_DIR="${BACKUP_ROOT}/hours"
DAYS_DIR="${BACKUP_ROOT}/days"
WEEK_DIR="${BACKUP_ROOT}/week"

HOURLY_KEEP=24
DAILY_KEEP=2
WEEKLY_KEEP=1

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

die() {
  log "ERREUR: $*" >&2
  exit 1
}

[[ -n "$MYSQL_DATABASE" ]] || die "MYSQL_DATABASE doit être défini."
[[ -n "$MYSQL_USER" ]]     || die "MYSQL_USER doit être défini."

mkdir -p "$HOURS_DIR" "$DAYS_DIR" "$WEEK_DIR"
log "Dossiers de sauvegarde vérifiés sous ${BACKUP_ROOT}"

# Supprime les fichiers au-delà des N plus récents (ls -t = plus récent en premier).
prune_keep_newest() {
  local dir=$1
  local keep=$2
  local label=$3

  shopt -s nullglob
  local -a files=( "$dir"/*.sql.gz )
  shopt -u nullglob

  if ((${#files[@]} <= keep)); then
    return 0
  fi

  local idx=0
  while IFS= read -r f; do
    ((idx += 1))
    if ((idx > keep)); then
      rm -f "$f"
      log "Nettoyage effectué (${label}): supprimé $(basename "$f")"
    fi
  done < <(ls -t "${files[@]}")
}

run_dump() {
  local dest_dir=$1
  local ts
  ts=$(date +%Y-%m-%d_%H-%M-%S)
  local outfile="${dest_dir}/${ts}.sql.gz"

  if mysqldump \
    -h"$MYSQL_HOST" \
    -u"$MYSQL_USER" \
    -p"$MYSQL_PASSWORD" \
    --single-transaction \
    --routines \
    --events \
    --triggers \
    "$MYSQL_DATABASE" | gzip -c >"$outfile"
  then
    :
  else
    rm -f "$outfile"
    die "Échec du dump MySQL (mysqldump ou gzip)."
  fi
}

# --- Hourly : à chaque exécution ---
run_dump "$HOURS_DIR"
log "Backup hourly créé dans ${HOURS_DIR}"
prune_keep_newest "$HOURS_DIR" "$HOURLY_KEEP" "hourly"

current_hour=$(date +%H)
current_dow=$(date +%w) # 0 = dimanche

# --- Daily : uniquement à l'heure 00 ---
if [[ "$current_hour" == "00" ]]; then
  run_dump "$DAYS_DIR"
  log "Backup daily créé dans ${DAYS_DIR}"
  prune_keep_newest "$DAYS_DIR" "$DAILY_KEEP" "daily"
fi

# --- Weekly : dimanche à 00h ---
if [[ "$current_hour" == "00" && "$current_dow" == "0" ]]; then
  run_dump "$WEEK_DIR"
  log "Backup weekly créé dans ${WEEK_DIR}"
  prune_keep_newest "$WEEK_DIR" "$WEEKLY_KEEP" "weekly"
fi

log "Sauvegarde terminée avec succès."
