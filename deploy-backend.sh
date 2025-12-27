#!/bin/bash

# Deployment script for Django Backend to Cloud Run
# Usage: ./deploy-backend.sh [PROJECT_ID]

set -e

PROJECT_ID=${1:-${GOOGLE_CLOUD_PROJECT}}
if [ -z "$PROJECT_ID" ]; then
    echo "Error: PROJECT_ID not set. Usage: ./deploy-backend.sh PROJECT_ID"
    exit 1
fi

echo "🚀 Deploying Django Backend to Cloud Run..."
echo "Project ID: $PROJECT_ID"

# Set project
gcloud config set project $PROJECT_ID

# Navigate to backend directory
cd django-backend

# Build and submit
echo "📦 Building container..."
gcloud builds submit --tag gcr.io/$PROJECT_ID/unitrade-backend

# Get Cloud SQL connection name
CLOUD_SQL_CONNECTION=$(gcloud sql instances describe unitradegh --format="value(connectionName)" 2>/dev/null || echo "$PROJECT_ID:europe-west1:unitrade-db")

# Get service account
SERVICE_ACCOUNT="946167918479-compute@developer.gserviceaccount.com"

# Get bucket name
BUCKET_NAME=${GS_BUCKET_NAME:-"unitradegh"}

# Deploy
echo "🚀 Deploying to Cloud Run..."
gcloud run deploy unitrade-backend \
  --image gcr.io/$PROJECT_ID/unitrade-backend \
  --platform managed \
  --region europe-west1 \
  --allow-unauthenticated \
  --add-cloudsql-instances $CLOUD_SQL_CONNECTION \
  --service-account $SERVICE_ACCOUNT \
  --set-env-vars "USE_POSTGRES=True,USE_GCS=True,GS_BUCKET_NAME=$BUCKET_NAME,DEBUG=False" \
  --set-secrets "DJANGO_SECRET_KEY=django-secret-key:latest,DB_PASSWORD=db-password:latest,EMAIL_HOST_PASSWORD=email-password:latest" \
  --memory 512Mi \
  --cpu 1 \
  --min-instances 0 \
  --max-instances 10 \
  --port 8080 \
  --quiet

# Get service URL
SERVICE_URL=$(gcloud run services describe unitrade-backend \
  --region europe-west1 \
  --format="value(status.url)")

echo "✅ Backend deployed successfully!"
echo "🌐 Service URL: $SERVICE_URL"
echo ""
echo "📝 Next steps:"
echo "1. Update CORS settings with this URL"
echo "2. Update frontend REACT_APP_API_URL"
echo "3. Run database migrations"

cd ..

