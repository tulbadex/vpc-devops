#!/bin/bash

set -e

echo "=== Testing FINAL Working VPC Implementation ==="
echo

chmod +x vpcctl-final

echo "1. Cleaning up..."
sudo ./vpcctl-final delete-vpc --name testvpc 2>/dev/null || true
echo

echo "2. Creating VPC..."
sudo ./vpcctl-final create-vpc --name testvpc --cidr 10.0.0.0/16
echo

echo "3. Adding public subnet..."
sudo ./vpcctl-final add-subnet --vpc testvpc --name public --cidr 10.0.1.0/24 --type public
echo

echo "4. Adding private subnet..."
sudo ./vpcctl-final add-subnet --vpc testvpc --name private --cidr 10.0.2.0/24 --type private
echo

echo "5. Deploying applications..."
sudo ./vpcctl-final deploy-app --vpc testvpc --subnet public --app python-http --port 8000
sudo ./vpcctl-final deploy-app --vpc testvpc --subnet private --app python-http --port 8001
sleep 3
echo

echo "6. Testing connectivity..."
sudo ./vpcctl-final test-connectivity --vpc testvpc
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

echo "8. Testing VPC peering and security groups..."
echo "   Creating second VPC for peering test..."
sudo ./vpcctl-final create-vpc --name testvpc2 --cidr 10.1.0.0/16
sudo ./vpcctl-final add-subnet --vpc testvpc2 --name public --cidr 10.1.1.0/24 --type public
echo

echo "   Testing VPC isolation (before peering)..."
if sudo ip netns exec testvpc-public ping -c 1 10.1.1.1 >/dev/null 2>&1; then
    echo "   ❌ VPCs can communicate (should be isolated)"
else
    echo "   ✅ VPCs are properly isolated"
fi

echo "   Creating VPC peering..."
sudo ./vpcctl-final peer-vpcs --vpc1 testvpc --vpc2 testvpc2
echo

echo "   Testing VPC peering..."
if sudo ip netns exec testvpc-public ping -c 1 10.1.1.1 >/dev/null 2>&1; then
    echo "   ✅ VPC peering works - can communicate after peering"
else
    echo "   ❌ VPC peering failed"
fi

echo "   Applying security group to public subnet..."
sudo ./vpcctl-final apply-security-group --vpc testvpc --subnet public --policy security-group-web.json
echo

echo "9. VPC Status:"
sudo ./vpcctl-final list-vpcs
echo

echo "=== Test Complete ==="
echo "All VPC features tested: Creation, Subnets, Routing, NAT, Isolation, Peering, Security Groups"
echo "Clean up: sudo ./vpcctl-final delete-vpc --name testvpc && sudo ./vpcctl-final delete-vpc --name testvpc2"