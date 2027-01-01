#!/bin/sh
# Met le site en ligne sur Firebase Hosting (à lancer dans Google Cloud Shell).
#   sh publier.sh                      -> le projet Firebase est proposé automatiquement
#   sh publier.sh ID_DU_PROJET [COMPTE_GITHUB/DEPOT]
#   SITE=mon-nom sh publier.sh ...     -> adresse https://mon-nom.web.app
# Le dépôt GitHub doit être public et contenir tsipy-kanety.apk.
set -e
cd "$(dirname "$0")"
PROJET=${1:-}
DEPOT=${2:-midium-aerende/tsipy-kanety}
if ! echo "$DEPOT" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$'; then
  echo "Usage : sh publier.sh [ID_DU_PROJET_FIREBASE] [COMPTE_GITHUB/DEPOT]"
  exit 1
fi

if [ -z "$PROJET" ]; then
  echo "Recherche de tes projets Firebase..."
  if ! liste=$(firebase projects:list --json); then
    echo "Firebase ne te reconnaît pas. Tape : firebase login --no-localhost"
    echo "puis relance ce script."
    exit 1
  fi
  ids=$(printf '%s' "$liste" | node -e 'let t="";process.stdin.on("data",d=>t+=d).on("end",()=>{for(const p of JSON.parse(t).result||[])console.log(p.projectId)})')
  if [ -z "$ids" ]; then
    echo "Aucun projet Firebase sur ce compte Google."
    echo "Vérifie le compte, ou crée un projet sur console.firebase.google.com."
    exit 1
  fi
  if [ "$(echo "$ids" | wc -l)" -eq 1 ]; then
    PROJET=$ids
  else
    echo "Tes projets :"
    echo "$ids" | nl
    printf "Numéro du projet à utiliser : "
    read -r num
    case $num in ''|*[!0-9]*) echo "Annulé."; exit 1 ;; esac
    PROJET=$(echo "$ids" | sed -n "${num}p")
    if [ -z "$PROJET" ]; then echo "Numéro inconnu. Annulé."; exit 1; fi
  fi
  echo "Le site ira sur le projet : $PROJET"
  echo "S'il y a déjà un site sur ce projet, il sera remplacé."
  printf "Continuer ? (o/n) : "
  read -r rep
  case $rep in o|O|oui|Oui) ;; *) echo "Annulé."; exit 1 ;; esac
fi

# l'APK peut être joint à une release, ou simplement posé à la racine du dépôt
APK=""
for url in "https://github.com/$DEPOT/releases/latest/download/tsipy-kanety.apk" "https://github.com/$DEPOT/raw/main/tsipy-kanety.apk"; do
  if curl -fsL -r 0-0 -o /dev/null "$url"; then APK="$url"; break; fi
done
if [ -z "$APK" ]; then
  echo "tsipy-kanety.apk est introuvable dans le dépôt $DEPOT."
  echo "Vérifie que le dépôt est public et qu'il contient ce fichier (release ou racine)."
  exit 1
fi
sed "s#__APK_URL__#$APK#g" index.modele.html > public/index.html
if [ -z "${SITE:-}" ]; then
  firebase deploy --only hosting --project "$PROJET"
  exit
fi

# adresse choisie : on crée le site s'il n'existe pas encore dans le projet
if ! firebase hosting:sites:get "$SITE" --project "$PROJET" >/dev/null 2>&1; then
  if ! firebase hosting:sites:create "$SITE" --project "$PROJET"; then
    echo "Impossible de créer $SITE.web.app (le nom est peut-être déjà pris)."
    exit 1
  fi
fi
node -e 'const fs=require("fs"),c=JSON.parse(fs.readFileSync("firebase.json","utf8"));c.hosting.site=process.argv[1];fs.writeFileSync("firebase.site.json",JSON.stringify(c))' "$SITE"
firebase deploy --only hosting --project "$PROJET" --config firebase.site.json
