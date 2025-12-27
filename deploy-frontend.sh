#!/bin/bash

# Deployment script for React Frontend to Cloud Run
# Usage: ./deploy-frontend.sh [PROJECT_ID] [BACKEND_URL]

set -e

PROJECT_ID=${1:-${GOOGLE_CLOUD_PROJECT}}
BACKEND_URL=${2:-""}

if [ -z "$PROJECT_ID" ]; then
    echo "Error: PROJECT_ID not set. Usage: ./deploy-frontend.sh PROJECT_ID [BACKEND_URL]"
    exit 1
fi

# If backend URL not provided, try to get it
if [ -z "$BACKEND_URL" ]; then
    BACKEND_URL=$(gcloud run services describe unitrade-backend \
      --region europe-west1 \
      --format="value(status.url)" 2>/dev/null || echo "")
    
    if [ -z "$BACKEND_URL" ]; then
        echo "⚠️  Warning: Could not get backend URL automatically"
        echo "Please provide it manually: ./deploy-frontend.sh $PROJECT_ID https://unitrade-backend-946167918479.europe-west1.run.app"
        exit 1
    fi
fi

echo "🚀 Deploying React Frontend to Cloud Run..."
echo "Project ID: $PROJECT_ID"
echo "Backend URL: $BACKEND_URL"

# Set project
gcloud config set project $PROJECT_ID

# Build and submit
echo "📦 Building container..."
gcloud builds submit \
  --config cloudbuild-frontend-simple.yaml \
  --substitutions _REACT_APP_API_URL="$BACKEND_URL/api"

# Deploy
echo "🚀 Deploying to Cloud Run..."
gcloud run deploy unitrade-frontend \
  --image gcr.io/$PROJECT_ID/unitrade-frontend \
  --platform managed \
  --region europe-west1 \
  --allow-unauthenticated \
  --set-env-vars "REACT_APP_API_URL=$BACKEND_URL/api" \
  --memory 256Mi \
  --cpu 1 \
  --min-instances 0 \
  --max-instances 10 \
  --port 80 \
  --quiet

# Get service URL
SERVICE_URL=$(gcloud run services describe unitrade-frontend \
  --region europe-west1 \
  --format="value(status.url)")

echo "✅ Frontend deployed successfully!"
echo "🌐 Service URL: $SERVICE_URL"
echo ""
echo "📝 Next steps:"
echo "1. Update CORS settings in backend with this URL"
echo "2. Test the application"

