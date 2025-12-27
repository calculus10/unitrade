#!/usr/bin/env python3
"""
Quick script to verify credentials.json file location and format
"""
import os
import json
import sys
from pathlib import Path

# Expected location
BASE_DIR = Path(__file__).parent / 'django-backend' / 'backend'
CREDENTIALS_PATH = BASE_DIR / 'credentials.json'

def verify_credentials():
    print("=" * 60)
    print("Credentials.json Verification")
    print("=" * 60)
    
    # Check if file exists
    print(f"\n📍 Checking location: {CREDENTIALS_PATH}")
    if not CREDENTIALS_PATH.exists():
        print(f"❌ File NOT FOUND at expected location!")
        print(f"\n💡 Expected location: django-backend/backend/credentials.json")
        print(f"💡 Current working directory: {os.getcwd()}")
        return False
    
    print(f"✅ File found!")
    
    # Check if it's valid JSON
    try:
        with open(CREDENTIALS_PATH, 'r') as f:
            creds = json.load(f)
        print(f"✅ Valid JSON format")
    except json.JSONDecodeError as e:
        print(f"❌ Invalid JSON format: {e}")
        return False
    except Exception as e:
        print(f"❌ Error reading file: {e}")
        return False
    
    # Check required fields
    required_fields = ['type', 'project_id', 'private_key', 'client_email']
    missing_fields = [field for field in required_fields if field not in creds]
    
    if missing_fields:
        print(f"❌ Missing required fields: {missing_fields}")
        return False
    
    print(f"✅ All required fields present")
    
    # Verify it's a service account
    if creds.get('type') != 'service_account':
        print(f"❌ Wrong type: Expected 'service_account', got '{creds.get('type')}'")
        return False
    
    print(f"✅ Correct type: service_account")
    
    # Display key info (safely)
    print(f"\n📋 Credentials Info:")
    print(f"   Project ID: {creds.get('project_id', 'N/A')}")
    print(f"   Client Email: {creds.get('client_email', 'N/A')}")
    print(f"   Private Key ID: {creds.get('private_key_id', 'N/A')[:20]}...")
    
    # Try to load with google.oauth2
    try:
        from google.oauth2 import service_account
        service_account.Credentials.from_service_account_file(str(CREDENTIALS_PATH))
        print(f"\n✅ Credentials can be loaded by Google Auth library")
    except ImportError:
        print(f"\n⚠️  google-auth library not installed (install with: pip install google-auth)")
    except Exception as e:
        print(f"\n❌ Error loading credentials: {e}")
        return False
    
    print(f"\n" + "=" * 60)
    print(f"✅ ALL CHECKS PASSED - Credentials are valid!")
    print(f"=" * 60)
    return True

if __name__ == '__main__':
    success = verify_credentials()
    sys.exit(0 if success else 1)


