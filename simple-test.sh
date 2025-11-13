#!/bin/bash

# Simple VPC Test - Manual Commands
# Run these commands step by step to test VPC functionality

echo "=== Simple VPC Test ==="
echo "Run these commands manually to test:"
echo

echo "1. Clean up any existing setup:"
echo "sudo ip netns del test-public 2>/dev/null || true"
echo "sudo ip netns del test-private 2>/dev/null || true"
echo "sudo ip link del vpc-test 2>/dev/null || true"
echo "sudo iptables -t nat -F POSTROUTING"
echo "sudo iptables -F FORWARD"
echo

echo "2. Create VPC bridge:"
echo "sudo ip link add vpc-test type bridge"
echo "sudo ip link set vpc-test up"
echo "sudo ip addr add 10.0.0.1/16 dev vpc-test"
echo

echo "3. Create public subnet namespace:"
echo "sudo ip netns add test-public"
echo "sudo ip link add veth-pub type veth peer name veth-pub-ns"
echo "sudo ip link set veth-pub-ns netns test-public"
echo "sudo ip link set veth-pub master vpc-test"
echo "sudo ip link set veth-pub up"
echo

echo "4. Configure public subnet:"
echo "sudo ip netns exec test-public ip link set veth-pub-ns up"
echo "sudo ip netns exec test-public ip addr add 10.0.1.1/24 dev veth-pub-ns"
echo "sudo ip netns exec test-public ip link set lo up"
echo "sudo ip netns exec test-public ip route add default via 10.0.0.1"
echo

echo "5. Create private subnet namespace:"
echo "sudo ip netns add test-private"
echo "sudo ip link add veth-priv type veth peer name veth-priv-ns"
echo "sudo ip link set veth-priv-ns netns test-private"
echo "sudo ip link set veth-priv master vpc-test"
echo "sudo ip link set veth-priv up"
echo

echo "6. Configure private subnet:"
echo "sudo ip netns exec test-private ip link set veth-priv-ns up"
echo "sudo ip netns exec test-private ip addr add 10.0.2.1/24 dev veth-priv-ns"
echo "sudo ip netns exec test-private ip link set lo up"
echo "sudo ip netns exec test-private ip route add default via 10.0.0.1"
echo

echo "7. Enable forwarding and NAT:"
echo "sudo echo 1 > /proc/sys/net/ipv4/ip_forward"
echo "sudo iptables -t nat -A POSTROUTING -s 10.0.1.0/24 -o eth0 -j MASQUERADE"
echo "sudo iptables -A FORWARD -i vpc-test -o vpc-test -j ACCEPT"
echo "sudo iptables -A FORWARD -i vpc-test -o eth0 -j ACCEPT"
echo "sudo iptables -A FORWARD -i eth0 -o vpc-test -m state --state RELATED,ESTABLISHED -j ACCEPT"
echo

echo "8. Test connectivity:"
echo "# Test inter-subnet communication:"
echo "sudo ip netns exec test-public ping -c 1 10.0.2.1"
echo
echo "# Test internet access from public subnet:"
echo "sudo ip netns exec test-public ping -c 1 8.8.8.8"
echo
echo "# Test that private subnet has no internet (should fail):"
echo "sudo ip netns exec test-private ping -c 1 8.8.8.8"
echo

echo "9. Deploy test applications:"
echo "sudo ip netns exec test-public python3 -m http.server 8000 &"
echo "sudo ip netns exec test-private python3 -m http.server 8001 &"
echo

echo "10. Test HTTP connectivity:"
echo "# From private to public subnet:"
echo "sudo ip netns exec test-private curl -s http://10.0.1.1:8000 | head -5"
echo

echo "=== Copy and paste these commands one by one to test ==="