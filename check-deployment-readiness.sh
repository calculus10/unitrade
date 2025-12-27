#!/bin/bash

# Deployment Readiness Check for Django Backend
# Usage: ./check-deployment-readiness.sh [PROJECT_ID]

set -e

PROJECT_ID=${1:-${GOOGLE_CLOUD_PROJECT}}
if [ -z "$PROJECT_ID" ]; then
    echo "Error: PROJECT_ID not set. Usage: ./check-deployment-readiness.sh PROJECT_ID"
    exit 1
fi

echo "=========================================="
echo "Deployment Readiness Check"
echo "Project ID: $PROJECT_ID"
echo "=========================================="
echo ""

# Set project
gcloud config set project $PROJECT_ID

ERRORS=0
WARNINGS=0

# 1. Check credentials.json
echo "1. Checking credentials.json..."
if [ -f "django-backend/backend/credentials.json" ]; then
    echo "   ✅ credentials.json exists"
    if python verify-credentials.py > /dev/null 2>&1; then
        echo "   ✅ credentials.json is valid"
    else
        echo "   ❌ credentials.json is invalid"
        ((ERRORS++))
    fi
else
    echo "   ❌ credentials.json not found"
    ((ERRORS++))
fi
echo ""

# 2. Check Cloud SQL instance
echo "2. Checking Cloud SQL instance..."
if gcloud sql instances describe unitrade-db > /dev/null 2>&1; then
    echo "   ✅ Cloud SQL instance 'unitrade-db' exists"
    CONNECTION=$(gcloud sql instances describe unitrade-db --format="value(connectionName)" 2>/dev/null)
    echo "   📍 Connection: $CONNECTION"
    
    # Check database
    if gcloud sql databases describe unitradegh --instance=unitrade-db > /dev/null 2>&1; then
        echo "   ✅ Database 'unitradegh' exists"
    else
        echo "   ⚠️  Database 'unitradegh' not found (will be created on first migration)"
        ((WARNINGS++))
    fi
else
    echo "   ❌ Cloud SQL instance 'unitrade-db' not found"
    echo "   💡 Create it with: gcloud sql instances create unitrade-db --database-version=POSTGRES_15 --tier=db-f1-micro --region=europe-west1"
    ((ERRORS++))
fi
echo ""

# 3. Check Cloud Storage bucket
echo "3. Checking Cloud Storage bucket..."
BUCKET_NAME="unitradegh-media"
if gsutil ls -b gs://$BUCKET_NAME > /dev/null 2>&1; then
    echo "   ✅ Bucket 'gs://$BUCKET_NAME' exists"
else
    echo "   ⚠️  Bucket 'gs://$BUCKET_NAME' not found"
    echo "   💡 Create it with: gsutil mb -p $PROJECT_ID -c STANDARD -l europe-west1 gs://$BUCKET_NAME"
    ((WARNINGS++))
fi
echo ""

# 4. Check service account
echo "4. Checking service account..."
SERVICE_ACCOUNT="unitrade-sa@$PROJECT_ID.iam.gserviceaccount.com"
if gcloud iam service-accounts describe $SERVICE_ACCOUNT > /dev/null 2>&1; then
    echo "   ✅ Service account exists: $SERVICE_ACCOUNT"
    
    # Check permissions
    echo "   Checking permissions..."
    HAS_CLOUDSQL=$(gcloud projects get-iam-policy $PROJECT_ID --flatten="bindings[].members" --filter="bindings.members:serviceAccount:$SERVICE_ACCOUNT AND bindings.role:roles/cloudsql.client" --format="value(bindings.role)" 2>/dev/null | wc -l)
    HAS_STORAGE=$(gcloud projects get-iam-policy $PROJECT_ID --flatten="bindings[].members" --filter="bindings.members:serviceAccount:$SERVICE_ACCOUNT AND bindings.role:roles/storage.admin" --format="value(bindings.role)" 2>/dev/null | wc -l)
    
    if [ "$HAS_CLOUDSQL" -gt 0 ]; then
        echo "   ✅ Has Cloud SQL Client role"
    else
        echo "   ❌ Missing Cloud SQL Client role"
        echo "   💡 Grant with: gcloud projects add-iam-policy-binding $PROJECT_ID --member=\"serviceAccount:$SERVICE_ACCOUNT\" --role=\"roles/cloudsql.client\""
        ((ERRORS++))
    fi
    
    if [ "$HAS_STORAGE" -gt 0 ]; then
        echo "   ✅ Has Storage Admin role"
    else
        echo "   ❌ Missing Storage Admin role"
        echo "   💡 Grant with: gcloud projects add-iam-policy-binding $PROJECT_ID --member=\"serviceAccount:$SERVICE_ACCOUNT\" --role=\"roles/storage.admin\""
        ((ERRORS++))
    fi
else
    echo "   ❌ Service account not found: $SERVICE_ACCOUNT"
    echo "   💡 Create it with: gcloud iam service-accounts create unitrade-sa --display-name=\"UniTrade Service Account\""
    ((ERRORS++))
fi
echo ""

# 5. Check secrets (optional)
echo "5. Checking secrets (optional)..."
if gcloud secrets describe django-secret-key > /dev/null 2>&1; then
    echo "   ✅ django-secret-key exists"
else
    echo "   ⚠️  django-secret-key not found (optional, but recommended)"
    ((WARNINGS++))
fi

if gcloud secrets describe db-password > /dev/null 2>&1; then
    echo "   ✅ db-password exists"
else
    echo "   ⚠️  db-password not found (optional, but recommended)"
    ((WARNINGS++))
fi
echo ""

# 6. Check APIs enabled
echo "6. Checking required APIs..."
APIS=("cloudbuild.googleapis.com" "run.googleapis.com" "sqladmin.googleapis.com" "storage-component.googleapis.com")
for API in "${APIS[@]}"; do
    if gcloud services list --enabled --filter="name:$API" --format="value(name)" | grep -q "$API"; then
        echo "   ✅ $API enabled"
    else
        echo "   ❌ $API not enabled"
        echo "   💡 Enable with: gcloud services enable $API"
        ((ERRORS++))
    fi
done
echo ""

# 7. Check Dockerfile
echo "7. Checking Dockerfile..."
if [ -f "django-backend/Dockerfile" ]; then
    echo "   ✅ Dockerfile exists"
else
    echo "   ❌ Dockerfile not found"
    ((ERRORS++))
fi

if [ -f "django-backend/requirements.txt" ]; then
    echo "   ✅ requirements.txt exists"
else
    echo "   ❌ requirements.txt not found"
    ((ERRORS++))
fi
echo ""

# 8. Check deployment script
echo "8. Checking deployment script..."
if [ -f "deploy-backend.sh" ]; then
    echo "   ✅ deploy-backend.sh exists"
    if [ -x "deploy-backend.sh" ]; then
        echo "   ✅ deploy-backend.sh is executable"
    else
        echo "   ⚠️  deploy-backend.sh is not executable"
        echo "   💡 Make executable with: chmod +x deploy-backend.sh"
        ((WARNINGS++))
    fi
else
    echo "   ❌ deploy-backend.sh not found"
    ((ERRORS++))
fi
echo ""

# Summary
echo "=========================================="
echo "Summary"
echo "=========================================="
echo "Errors: $ERRORS"
echo "Warnings: $WARNINGS"
echo ""

if [ $ERRORS -eq 0 ]; then
    if [ $WARNINGS -eq 0 ]; then
        echo "✅ READY TO DEPLOY!"
        echo ""
        echo "Next step:"
        echo "  ./deploy-backend.sh $PROJECT_ID"
    else
        echo "⚠️  READY TO DEPLOY (with warnings)"
        echo ""
        echo "You can proceed, but consider fixing the warnings first."
        echo "Next step:"
        echo "  ./deploy-backend.sh $PROJECT_ID"
    fi
else
    echo "❌ NOT READY - Fix errors above first"
    echo ""
    echo "After fixing errors, run this check again:"
    echo "  ./check-deployment-readiness.sh $PROJECT_ID"
    exit 1
fi


