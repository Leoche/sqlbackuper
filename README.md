# sqlbackuper

Script bash de sauvegarde MySQL avec rotation horaire, quotidienne et hebdomadaire (voir `sqlbackuper.sh`).

## Prérequis

- `bash`, `mysqldump`, `gzip` (client MySQL installé sur la machine qui exécute le script)
- Droits suffisants sur la base à dumper

## Installation rapide

```bash
chmod +x sqlbackuper.sh
```

Les sauvegardes sont écrites sous `backups/` par défaut (`hours/`, `days/`, `week/`), sauf si vous définissez `BACKUP_ROOT`.

## Variables d’environnement

| Variable | Obligatoire | Défaut | Description |
|----------|-------------|--------|-------------|
| `MYSQL_DATABASE` | oui | — | Nom de la base |
| `MYSQL_USER` | oui | — | Utilisateur MySQL |
| `MYSQL_PASSWORD` | non* | vide | Mot de passe |
| `MYSQL_HOST` | non | `127.0.0.1` | Hôte du serveur MySQL |
| `BACKUP_ROOT` | non | `backups` | Dossier racine des sauvegardes |

\* Peut rester vide si l’authentification ne nécessite pas de mot de passe (peu fréquent en production).

## Tâche cron : mise en place

1. **Tester le script à la main** (depuis le répertoire où vous voulez créer `backups/`, ou avec `BACKUP_ROOT` absolu) :

   ```bash
   export MYSQL_HOST=127.0.0.1
   export MYSQL_DATABASE=ma_base
   export MYSQL_USER=backup_user
   export MYSQL_PASSWORD='mot_de_passe'
   export BACKUP_ROOT=/var/backups/mysql
   /chemin/absolu/vers/sqlbackuper.sh
   ```

2. **Ouvrir la crontab** de l’utilisateur qui doit lancer les sauvegardes (souvent un compte dédié ou `root`) :

   ```bash
   crontab -e
   ```

3. **Ajouter une ligne** qui s’exécute **toutes les heures**. Pour que les sauvegardes **daily** (minuit) et **weekly** (dimanche minuit) se déclenchent comme prévu, lancez la tâche **à la minute 0** de chaque heure (par ex. `0 * * * *`).

   Exemple avec variables en ligne et journalisation :

   ```cron
   PATH=/usr/local/bin:/usr/bin:/bin
   0 * * * * MYSQL_HOST=127.0.0.1 MYSQL_DATABASE=ma_base MYSQL_USER=backup_user MYSQL_PASSWORD='mot_de_passe' BACKUP_ROOT=/var/backups/mysql /chemin/absolu/vers/sqlbackuper.sh >> /var/log/sqlbackuper.log 2>&1
   ```

   - Utilisez des **chemins absolus** pour le script et `BACKUP_ROOT` si le répertoire de travail de cron ne vous convient pas (souvent le `$HOME` de l’utilisateur).
   - Si `mysqldump` n’est pas trouvé, complétez `PATH` (emplacement typique : `/usr/local/mysql/bin` sur certaines installations macOS, `/usr/bin` sur beaucoup de Linux).

4. **Vérifier** après une heure que les fichiers `.sql.gz` apparaissent dans `BACKUP_ROOT/hours/` (et à minuit dans `days/`, le dimanche minuit dans `week/`).

### Rappel sur le planning

| Type | Condition dans le script |
|------|---------------------------|
| Hourly | à chaque exécution |
| Daily | uniquement quand l’**heure locale** est `00` |
| Weekly | **dimanche** à **00h** locale |

Si la cron tourne à `15 * * * *` (à la 15ᵉ minute), les dumps daily/weekly ne partiront **pas** à minuit pile ; seules les sauvegardes horaires suivront la cadence. Pour respecter la logique daily/weekly du script, privilégiez `0 * * * *`.

### Sécurité du mot de passe dans cron

La ligne crontab est lisible par l’utilisateur propriétaire (et `root` sur la machine). En production, on préfère souvent un fichier de configuration **non versionné**, des droits `chmod 600`, et un appel du type `bash -c 'source /chemin/vers/env.sh && /chemin/vers/sqlbackuper.sh'`, ou un compte MySQL avec droits limités au seul dump.
