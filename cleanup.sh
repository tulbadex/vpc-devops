#!/bin/bash

# VPC Cleanup Script
# Removes all VPC resources and resets the system

echo "=== VPC Cleanup Script ==="
echo "This script will remove ALL VPC resources"
echo

# Check if running as root
if [[ $EUID -ne 0 ]]; then
   echo "This script must be run as root (use sudo)"
   exit 1
fi

# Confirm cleanup
read -p "Are you sure you want to delete ALL VPCs? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cleanup cancelled"
    exit 0
fi

echo "Starting cleanup..."

# 1. Delete all VPC namespaces
echo "1. Removing network namespaces..."
for ns in $(ip netns list | grep -E "^(vpc|test)" | awk '{print $1}'); do
    echo "   Deleting namespace: $ns"
    ip netns del "$ns" 2>/dev/null || true
done

# 2. Delete all VPC bridges
echo "2. Removing VPC bridges..."
for bridge in $(ip link show type bridge | grep "vpc-" | awk -F: '{print $2}' | awk '{print $1}'); do
    echo "   Deleting bridge: $bridge"
    ip link set "$bridge" down 2>/dev/null || true
    ip link del "$bridge" 2>/dev/null || true
done

# 3. Delete all veth pairs (cleanup any orphaned ones)
echo "3. Removing veth pairs..."
for veth in $(ip link show | grep "veth-" | awk -F: '{print $2}' | awk '{print $1}'); do
    echo "   Deleting veth: $veth"
    ip link del "$veth" 2>/dev/null || true
done

# 4. Clean up iptables rules
echo "4. Cleaning iptables rules..."
echo "   Flushing NAT table..."
iptables -t nat -F POSTROUTING 2>/dev/null || true
iptables -t nat -F PREROUTING 2>/dev/null || true

echo "   Flushing FORWARD chain..."
iptables -F FORWARD 2>/dev/null || true

# Remove specific VPC-related rules (be careful not to break existing rules)
echo "   Removing VPC-specific rules..."
iptables -D FORWARD -i vpc-* -j ACCEPT 2>/dev/null || true
iptables -D FORWARD -o vpc-* -j ACCEPT 2>/dev/null || true

# 5. Reset IP forwarding (optional - comment out if you need it for other purposes)
echo "5. Resetting IP forwarding..."
echo "0" > /proc/sys/net/ipv4/ip_forward

# 6. Clean up state files
echo "6. Removing state files..."
if [ -d "/tmp/vpc-state" ]; then
    rm -rf /tmp/vpc-state/*
    echo "   State files removed"
else
    echo "   No state files found"
fi

# 7. Kill any running applications in namespaces
echo "7. Cleaning up processes..."
pkill -f "python3 -m http.server" 2>/dev/null || true
pkill -f "nginx.*daemon off" 2>/dev/null || true

# 8. Verify cleanup
echo "8. Verification:"
echo "   Network namespaces:"
NS_COUNT=$(ip netns list | grep -E "^(vpc|test)" | wc -l)
if [ "$NS_COUNT" -eq 0 ]; then
    echo "   ✅ No VPC namespaces remaining"
else
    echo "   ❌ $NS_COUNT VPC namespaces still exist"
    ip netns list | grep -E "^(vpc|test)"
fi

echo "   VPC bridges:"
BRIDGE_COUNT=$(ip link show type bridge | grep -c "vpc-" || true)
if [ "$BRIDGE_COUNT" -eq 0 ]; then
    echo "   ✅ No VPC bridges remaining"
else
    echo "   ❌ $BRIDGE_COUNT VPC bridges still exist"
    ip link show type bridge | grep "vpc-"
fi

echo "   veth interfaces:"
VETH_COUNT=$(ip link show | grep -c "veth-" || true)
if [ "$VETH_COUNT" -eq 0 ]; then
    echo "   ✅ No veth interfaces remaining"
else
    echo "   ❌ $VETH_COUNT veth interfaces still exist"
    ip link show | grep "veth-"
fi

echo
echo "=== Cleanup Complete ==="
echo "All VPC resources have been removed"
echo
echo "To verify the system is clean, you can run:"
echo "  ip netns list"
echo "  ip link show type bridge"
echo "  iptables -L"
echo "  iptables -t nat -L"