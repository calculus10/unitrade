# PowerShell Deployment Script for Django Backend to Cloud Run
# Usage: .\deploy-backend.ps1 [PROJECT_ID]

param(
    [string]$PROJECT_ID = $env:GOOGLE_CLOUD_PROJECT
)

if ([string]::IsNullOrEmpty($PROJECT_ID)) {
    Write-Host "Error: PROJECT_ID not set. Usage: .\deploy-backend.ps1 PROJECT_ID" -ForegroundColor Red
    exit 1
}

Write-Host "🚀 Deploying Django Backend to Cloud Run..." -ForegroundColor Green
Write-Host "Project ID: $PROJECT_ID" -ForegroundColor Cyan

# Set project
gcloud config set project $PROJECT_ID

# Navigate to backend directory
Set-Location django-backend

# Build and submit
Write-Host "📦 Building container..." -ForegroundColor Yellow
gcloud builds submit --tag "gcr.io/$PROJECT_ID/unitrade-backend"

# Get Cloud SQL connection name
$CLOUD_SQL_CONNECTION = gcloud sql instances describe unitradegh --format="value(connectionName)" 2>$null
if ([string]::IsNullOrEmpty($CLOUD_SQL_CONNECTION)) {
    $CLOUD_SQL_CONNECTION = "$PROJECT_ID:europe-west1:unitrade-db"
}

# Get service account (default compute service account)
$SERVICE_ACCOUNT = "946167918479-compute@developer.gserviceaccount.com"

# Get bucket name
$BUCKET_NAME = if ($env:GS_BUCKET_NAME) { $env:GS_BUCKET_NAME } else { "unitradegh" }

# Deploy
Write-Host "🚀 Deploying to Cloud Run..." -ForegroundColor Yellow
gcloud run deploy unitrade-backend `
  --image "gcr.io/$PROJECT_ID/unitrade-backend" `
  --platform managed `
  --region europe-west1 `
  --allow-unauthenticated `
  --add-cloudsql-instances $CLOUD_SQL_CONNECTION `
  --service-account $SERVICE_ACCOUNT `
  --set-env-vars "USE_POSTGRES=True,USE_GCS=True,GS_BUCKET_NAME=$BUCKET_NAME,DEBUG=False" `
  --set-secrets "DJANGO_SECRET_KEY=django-secret-key:latest,DB_PASSWORD=db-password:latest,EMAIL_HOST_PASSWORD=email-password:latest" `
  --memory 512Mi `
  --cpu 1 `
  --min-instances 0 `
  --max-instances 10 `
  --port 8080 `
  --quiet

# Get service URL
$SERVICE_URL = gcloud run services describe unitrade-backend --region europe-west1 --format="value(status.url)"

Write-Host ""
Write-Host "✅ Backend deployed successfully!" -ForegroundColor Green
Write-Host "🌐 Service URL: $SERVICE_URL" -ForegroundColor Cyan
Write-Host ""
Write-Host "📝 Next steps:" -ForegroundColor Yellow
Write-Host "1. Update CORS settings with this URL"
Write-Host "2. Update frontend REACT_APP_API_URL"
Write-Host "3. Run database migrations"

Set-Location ..


