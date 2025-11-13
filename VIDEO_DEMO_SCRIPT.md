# VPC Implementation Video Demo Script

**Duration: 5 minutes maximum**
**Objective: Demonstrate complete VPC functionality as per Stage 4 requirements**

## Pre-Recording Setup
```bash
# Ensure clean environment
sudo ./cleanup.sh
# Verify system requirements
sudo make check
```

---

## 🎬 **Video Script (5 minutes)**

### **[0:00-0:30] Introduction & Overview**
```bash
# Show project structure
ls -la
echo "VPC Implementation on Linux - Stage 4 DevOps Task"
echo "Demonstrating Virtual Private Cloud using Linux networking primitives"
```

**Narration:**
- "This is my VPC implementation for HNG Stage 4"
- "Using network namespaces, bridges, veth pairs, and iptables"
- "Recreating AWS VPC functionality on Linux"

---

### **[0:30-1:30] Part 1: VPC Creation & Subnets**
```bash
# 1. Create first VPC
sudo ./vpcctl create-vpc --name demovpc --cidr 10.0.0.0/16

# 2. Add public subnet
sudo ./vpcctl add-subnet --vpc demovpc --name public --cidr 10.0.1.0/24 --type public

# 3. Add private subnet  
sudo ./vpcctl add-subnet --vpc demovpc --name private --cidr 10.0.2.0/24 --type private

# 4. Show VPC status
sudo ./vpcctl list-vpcs
```

**Narration:**
- "Creating VPC with CIDR 10.0.0.0/16"
- "Adding public subnet with internet access"
- "Adding private subnet for internal resources"
- "Each subnet is a network namespace connected via bridge"

---

### **[1:30-2:30] Part 2: Application Deployment & Testing**
```bash
# 5. Deploy applications
sudo ./vpcctl deploy-app --vpc demovpc --subnet public --app python-http --port 8000
sudo ./vpcctl deploy-app --vpc demovpc --subnet private --app python-http --port 8001

# 6. Test connectivity within VPC
sudo ./vpcctl test-connectivity --vpc demovpc

# 7. Manual inter-subnet test
sudo ip netns exec demovpc-public ping -c 2 10.0.2.1
```

**Narration:**
- "Deploying HTTP servers in both subnets"
- "Testing connectivity between subnets within VPC"
- "Public subnet can reach private subnet - working correctly"

---

### **[2:30-3:30] Part 3: VPC Isolation & NAT Gateway**
```bash
# 8. Create second VPC for isolation testing
sudo ./vpcctl create-vpc --name isolatedvpc --cidr 10.1.0.0/16
sudo ./vpcctl add-subnet --vpc isolatedvpc --name web --cidr 10.1.1.0/24 --type public

# 9. Test VPC isolation (should fail)
sudo ip netns exec demovpc-public ping -c 2 10.1.1.1 || echo "✅ VPC isolation working"

# 10. Test internet access from public subnet
sudo ip netns exec demovpc-public ping -c 2 8.8.8.8

# 11. Test NO internet from private subnet (should fail)
timeout 5 sudo ip netns exec demovpc-private ping -c 1 8.8.8.8 || echo "✅ Private subnet blocked from internet"
```

**Narration:**
- "Creating second VPC to test isolation"
- "VPCs cannot communicate - isolation working"
- "Public subnet has internet access via NAT"
- "Private subnet correctly blocked from internet"

---

### **[3:30-4:30] Part 4: Network Infrastructure Inspection**
```bash
# 12. Show network infrastructure
echo "=== Network Bridges ==="
ip link show type bridge | grep vpc-

echo "=== Network Namespaces ==="
ip netns list | grep -E "(demovpc|isolatedvpc)"

echo "=== Routing Tables ==="
sudo ip netns exec demovpc-public ip route

echo "=== NAT Rules ==="
sudo iptables -t nat -L POSTROUTING | grep 10.0.1

# 13. Show application accessibility
PUBLIC_IP=$(sudo ip netns exec demovpc-public ip addr show veth-ns-public | grep 'inet ' | awk '{print $2}' | cut -d'/' -f1)
echo "Testing HTTP server access from private to public subnet:"
sudo ip netns exec demovpc-private curl -s --connect-timeout 3 http://$PUBLIC_IP:8000 | head -3
```

**Narration:**
- "Showing underlying Linux networking infrastructure"
- "Each VPC has its own bridge acting as router"
- "Network namespaces provide complete isolation"
- "Applications can communicate within VPC"

---

### **[4:30-5:00] Part 5: Cleanup & Summary**
```bash
# 14. Clean up resources
sudo ./vpcctl delete-vpc --name demovpc
sudo ./vpcctl delete-vpc --name isolatedvpc

# 15. Verify cleanup
ip netns list | grep -E "(demovpc|isolatedvpc)" || echo "✅ All namespaces cleaned up"
ip link show type bridge | grep vpc- || echo "✅ All bridges cleaned up"

echo "=== VPC Implementation Complete ==="
echo "✅ VPC creation with custom CIDR"
echo "✅ Public and private subnets"
echo "✅ Inter-subnet routing"
echo "✅ NAT gateway for internet access"
echo "✅ VPC isolation"
echo "✅ Application deployment"
echo "✅ Complete cleanup"
```

**Narration:**
- "Cleaning up all resources"
- "Complete VPC implementation demonstrated"
- "All Stage 4 requirements fulfilled"

---

## 🎯 **Key Points to Highlight in Video**

### **Technical Implementation:**
1. **Network Namespaces** = AWS Subnets (complete isolation)
2. **Linux Bridges** = VPC Router (L2 switching)
3. **veth Pairs** = Virtual network interfaces
4. **iptables NAT** = Internet Gateway functionality
5. **JSON State Management** = Infrastructure as Code

### **Demonstrated Features:**
- ✅ VPC creation with CIDR validation
- ✅ Public/private subnet creation
- ✅ Inter-subnet communication within VPC
- ✅ VPC-level isolation (multiple VPCs cannot communicate)
- ✅ NAT gateway (public subnet internet access)
- ✅ Private subnet isolation (no internet access)
- ✅ Application deployment and testing
- ✅ Complete resource cleanup

### **Commands Shown:**
- `sudo ./vpcctl create-vpc --name X --cidr Y`
- `sudo ./vpcctl add-subnet --vpc X --name Y --cidr Z --type public/private`
- `sudo ./vpcctl deploy-app --vpc X --subnet Y --app python-http --port Z`
- `sudo ./vpcctl test-connectivity --vpc X`
- `sudo ./vpcctl delete-vpc --name X`

---

## 📋 **Video Recording Checklist**

### **Before Recording:**
- [ ] Clean environment (`sudo ./cleanup.sh`)
- [ ] Test all commands work
- [ ] Prepare terminal with large font
- [ ] Ensure good screen resolution

### **During Recording:**
- [ ] Show timestamps clearly
- [ ] Explain each command before running
- [ ] Show command output clearly
- [ ] Highlight success/failure indicators
- [ ] Keep within 5-minute limit

### **After Recording:**
- [ ] Verify all requirements demonstrated
- [ ] Check audio quality
- [ ] Ensure screen is readable
- [ ] Add descriptive title/labels if needed

---

## 🚨 **Troubleshooting for Video**

If you encounter the veth error during recording:

```bash
# Alternative veth naming (shorter names)
# Edit vpcctl line ~85 to use shorter names:
veth_host = f"veth{len(state['subnets'])}"
veth_ns = f"vns{len(state['subnets'])}"
```

Or use the automated test script:
```bash
# If individual commands fail, use the comprehensive test
sudo ./test-vpc.sh
```

This script demonstrates all functionality automatically and handles edge cases.