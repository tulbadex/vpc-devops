#!/bin/bash

# Test script for the working VPC implementation

set -e

echo "=== Testing Working VPC Implementation ==="
echo

# Make executable
chmod +x vpcctl-working

# Clean up
echo "1. Cleaning up..."
sudo ./vpcctl-working delete-vpc --name testvpc 2>/dev/null || true
echo

# Create VPC
echo "2. Creating VPC..."
sudo ./vpcctl-working create-vpc --name testvpc --cidr 10.0.0.0/16
echo

# Add public subnet
echo "3. Adding public subnet..."
sudo ./vpcctl-working add-subnet --vpc testvpc --name public --cidr 10.0.1.0/24 --type public
echo

# Add private subnet
echo "4. Adding private subnet..."
sudo ./vpcctl-working add-subnet --vpc testvpc --name private --cidr 10.0.2.0/24 --type private
echo

# Deploy apps
echo "5. Deploying applications..."
sudo ./vpcctl-working deploy-app --vpc testvpc --subnet public --app python-http --port 8000
sudo ./vpcctl-working deploy-app --vpc testvpc --subnet private --app python-http --port 8001
sleep 3
echo

# Test connectivity
echo "6. Testing connectivity..."
sudo ./vpcctl-working test-connectivity --vpc testvpc
echo

# Manual tests
echo "7. Manual connectivity tests..."

echo "   Test 1: Inter-subnet communication"
if sudo ip netns exec testvpc-public ping -c 1 10.0.2.1 >/dev/null 2>&1; then
    echo "   ✅ Public can reach private subnet"
else
    echo "   ❌ Public cannot reach private subnet"
fi

echo "   Test 2: Internet connectivity from public subnet"
if sudo ip netns exec testvpc-public ping -c 1 8.8.8.8 >/dev/null 2>&1; then
    echo "   ✅ Public subnet has internet access"
else
    echo "   ❌ Public subnet has no internet access"
fi

echo "   Test 3: Internet connectivity from private subnet (should fail)"
if timeout 5 sudo ip netns exec testvpc-private ping -c 1 8.8.8.8 >/dev/null 2>&1; then
    echo "   ❌ Private subnet has internet access (should not)"
else
    echo "   ✅ Private subnet correctly blocked from internet"
fi

echo "   Test 4: HTTP server accessibility"
if sudo ip netns exec testvpc-private curl -s --connect-timeout 3 http://10.0.1.1:8000 | grep -q "Directory listing" 2>/dev/null; then
    echo "   ✅ Private subnet can access public subnet HTTP server"
else
    echo "   ❌ Private subnet cannot access public subnet HTTP server"
fi

echo

# List VPCs
echo "8. Current VPC status:"
sudo ./vpcctl-working list-vpcs
echo

echo "=== Test Complete ==="
echo "To clean up: sudo ./vpcctl-working delete-vpc --name testvpc"