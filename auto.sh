#!/bin/sh
# Réglage unique, à lancer dans Google Cloud Shell.
# Publie le site sur https://tsipy-kanety.web.app puis autorise GitHub à le
# republier tout seul. Aucune clé secrète n'est créée ni enregistrée.
set -e
cd "$(dirname "$0")"
PROJET=gen-lang-client-0720264802
DEPOT=midium-aerende/tsipy-kanety
SITE=tsipy-kanety
COMPTE=github-tsipy
EMAIL=$COMPTE@$PROJET.iam.gserviceaccount.com
GROUPE=github
FOURNISSEUR=tsipy-kanety

echo "Ce réglage autorise la branche main de $DEPOT"
echo "à publier sur les sites web (Hosting) du projet $PROJET."
printf "Continuer ? (o/n) : "
read -r rep
case $rep in o|O|oui|Oui) ;; *) echo "Annulé."; exit 1 ;; esac

echo "1/4 Mise en ligne sur $SITE.web.app"
SITE=$SITE sh publier.sh "$PROJET" "$DEPOT"

echo "2/4 Activation des services Google"
gcloud services enable iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com \
  cloudresourcemanager.googleapis.com serviceusage.googleapis.com firebasehosting.googleapis.com \
  --project "$PROJET"
NUMERO=$(gcloud projects describe "$PROJET" --format='value(projectNumber)')

echo "3/4 Compte réservé à la publication"
if ! gcloud iam service-accounts describe "$EMAIL" --project "$PROJET" >/dev/null 2>&1; then
  gcloud iam service-accounts create "$COMPTE" --project "$PROJET" --display-name="GitHub : site Tsipy Kanety"
fi
for role in roles/firebasehosting.admin roles/serviceusage.apiKeysViewer roles/serviceusage.serviceUsageConsumer; do
  essai=0
  # un compte tout neuf met parfois quelques secondes à être reconnu
  until gcloud projects add-iam-policy-binding "$PROJET" --member="serviceAccount:$EMAIL" \
      --role="$role" --condition=None >/dev/null; do
    essai=$((essai+1))
    if [ "$essai" -ge 6 ]; then echo "Impossible de donner le rôle $role."; exit 1; fi
    sleep 10
  done
done

echo "4/4 Lien avec GitHub"
if ! gcloud iam workload-identity-pools describe "$GROUPE" --project "$PROJET" --location=global >/dev/null 2>&1; then
  gcloud iam workload-identity-pools create "$GROUPE" --project "$PROJET" --location=global --display-name="GitHub Actions"
fi
if ! gcloud iam workload-identity-pools providers describe "$FOURNISSEUR" --project "$PROJET" --location=global \
    --workload-identity-pool="$GROUPE" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools providers create-oidc "$FOURNISSEUR" --project "$PROJET" --location=global \
    --workload-identity-pool="$GROUPE" --display-name="Depot Tsipy Kanety" \
    --issuer-uri="https://token.actions.githubusercontent.com" \
    --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository" \
    --attribute-condition="assertion.repository == '$DEPOT' && assertion.ref == 'refs/heads/main'"
fi
gcloud iam service-accounts add-iam-policy-binding "$EMAIL" --project "$PROJET" \
  --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/projects/$NUMERO/locations/global/workloadIdentityPools/$GROUPE/attribute.repository/$DEPOT" >/dev/null

echo
echo "TERMINÉ. Site : https://$SITE.web.app"
echo "Numéro du projet : $NUMERO"
