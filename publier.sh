#!/bin/sh
# Met le site en ligne sur Firebase Hosting.
#   sh publier.sh ID_DU_PROJET_FIREBASE COMPTE_GITHUB/DEPOT
# Le dépôt GitHub doit être public et contenir tsipy-kanety.apk.
set -e
cd "$(dirname "$0")"
if [ $# -ne 2 ] || ! echo "$2" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$'; then
  echo "Usage : sh publier.sh ID_DU_PROJET_FIREBASE COMPTE_GITHUB/DEPOT"
  exit 1
fi
# l'APK peut être joint à une release, ou simplement posé à la racine du dépôt
APK=""
for url in "https://github.com/$2/releases/latest/download/tsipy-kanety.apk" "https://github.com/$2/raw/main/tsipy-kanety.apk"; do
  if curl -fsL -r 0-0 -o /dev/null "$url"; then APK="$url"; break; fi
done
if [ -z "$APK" ]; then
  echo "tsipy-kanety.apk est introuvable dans le dépôt $2."
  echo "Vérifie que le dépôt est public et qu'il contient ce fichier (release ou racine)."
  exit 1
fi
sed "s#__APK_URL__#$APK#g" index.modele.html > public/index.html
firebase deploy --only hosting --project "$1"
