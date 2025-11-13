#!/bin/bash

set -e

echo "=== VPC Implementation Test ==="
echo

chmod +x vpcctl

echo "1. Cleaning up..."
sudo ./vpcctl delete-vpc --name testvpc 2>/dev/null || true
sudo ./vpcctl delete-vpc --name testvpc2 2>/dev/null || true
echo

echo "2. Creating VPC..."
sudo ./vpcctl create-vpc --name testvpc --cidr 10.0.0.0/16
echo

echo "3. Adding public subnet..."
sudo ./vpcctl add-subnet --vpc testvpc --name public --cidr 10.0.1.0/24 --type public
echo

echo "4. Adding private subnet..."
sudo ./vpcctl add-subnet --vpc testvpc --name private --cidr 10.0.2.0/24 --type private
echo

echo "5. Deploying applications..."
sudo ./vpcctl deploy-app --vpc testvpc --subnet public --app python-http --port 8000
sudo ./vpcctl deploy-app --vpc testvpc --subnet private --app python-http --port 8001
sleep 3
echo

echo "6. Testing connectivity..."
sudo ./vpcctl test-connectivity --vpc testvpc
echo

echo "7. Manual tests..."

echo "   Test 1: Inter-subnet communication"
if sudo ip netns exec testvpc-public ping -c 1 10.0.2.1 >/dev/null 2>&1; then
    echo "   ✅ Public can reach private subnet"
else
    echo "   ❌ Public cannot reach private subnet"
fi

echo "   Test 2: Internet from public subnet"
if sudo ip netns exec testvpc-public ping -c 1 8.8.8.8 >/dev/null 2>&1; then
    echo "   ✅ Public subnet has internet access"
else
    echo "   ❌ Public subnet has no internet access"
fi

echo "   Test 3: Internet from private subnet (should fail)"
if timeout 5 sudo ip netns exec testvpc-private ping -c 1 8.8.8.8 >/dev/null 2>&1; then
    echo "   ❌ Private subnet has internet (should not)"
else
    echo "   ✅ Private subnet correctly blocked"
fi

echo "   Test 4: HTTP server accessibility"
if sudo ip netns exec testvpc-private curl -s --connect-timeout 3 http://10.0.1.1:8000 | grep -q "Directory" 2>/dev/null; then
    echo "   ✅ Private can access public HTTP server"
else
    echo "   ❌ Private cannot access public HTTP server"
fi

echo

echo "8. VPC Status:"
sudo ./vpcctl list-vpcs
echo

echo "=== Test Complete ==="
echo "Clean up: sudo ./vpcctl delete-vpc --name testvpc"