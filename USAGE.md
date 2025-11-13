# VPC Usage Guide

This guide demonstrates how to use the VPC implementation with practical examples.

## Prerequisites

- Linux system (Ubuntu/CentOS/RHEL)
- Root privileges (sudo access)
- Python 3.6+
- Standard Linux networking tools

## Basic Usage

### 1. Create a VPC

```bash
sudo ./vpcctl create-vpc --name myvpc --cidr 10.0.0.0/16
```

This creates:
- A Linux bridge named `vpc-myvpc`
- Gateway IP at `10.0.0.1`
- VPC state file in `/tmp/vpc-state/`

### 2. Add Subnets

#### Public Subnet (with internet access)
```bash
sudo ./vpcctl add-subnet --vpc myvpc --name public --cidr 10.0.1.0/24 --type public
```

#### Private Subnet (no internet access)
```bash
sudo ./vpcctl add-subnet --vpc myvpc --name private --cidr 10.0.2.0/24 --type private
```

Each subnet creates:
- Network namespace (e.g., `myvpc-public`)
- veth pair connecting namespace to bridge
- IP assignment and routing configuration
- NAT rules for public subnets

### 3. Deploy Applications

#### Web Server in Public Subnet
```bash
sudo ./vpcctl deploy-app --vpc myvpc --subnet public --app python-http --port 8000
```

#### Database in Private Subnet
```bash
sudo ./vpcctl deploy-app --vpc myvpc --subnet private --app python-http --port 8001
```

### 4. Test Connectivity

```bash
sudo ./vpcctl test-connectivity --vpc myvpc
```

### 5. List All VPCs

```bash
sudo ./vpcctl list-vpcs
```

### 6. Clean Up

```bash
sudo ./vpcctl delete-vpc --name myvpc
```

## Advanced Scenarios

### Multiple VPCs with Isolation

```bash
# Create first VPC
sudo ./vpcctl create-vpc --name vpc1 --cidr 10.0.0.0/16
sudo ./vpcctl add-subnet --vpc vpc1 --name web --cidr 10.0.1.0/24 --type public

# Create second VPC (isolated)
sudo ./vpcctl create-vpc --name vpc2 --cidr 10.1.0.0/16
sudo ./vpcctl add-subnet --vpc vpc2 --name app --cidr 10.1.1.0/24 --type public

# Deploy apps in both VPCs
sudo ./vpcctl deploy-app --vpc vpc1 --subnet web --app python-http --port 8000
sudo ./vpcctl deploy-app --vpc vpc2 --subnet app --app python-http --port 8000

# Test isolation - these should NOT be able to communicate
sudo ip netns exec vpc1-web ping -c 1 10.1.1.1  # Should fail
sudo ip netns exec vpc2-app ping -c 1 10.0.1.1  # Should fail
```

### Manual Testing Commands

#### Check Network Namespaces
```bash
ip netns list
```

#### Execute Commands in Namespace
```bash
sudo ip netns exec myvpc-public ip addr show
sudo ip netns exec myvpc-public ping 10.0.2.1
```

#### Check Bridge Configuration
```bash
ip link show type bridge
bridge link show
```

#### Test Internet Connectivity
```bash
# From public subnet (should work)
sudo ip netns exec myvpc-public ping -c 3 8.8.8.8

# From private subnet (should fail)
sudo ip netns exec myvpc-private ping -c 3 8.8.8.8
```

#### Test Application Access
```bash
# Get subnet IPs
PUBLIC_IP=$(sudo ip netns exec myvpc-public ip addr show veth-ns-public | grep 'inet ' | awk '{print $2}' | cut -d'/' -f1)
PRIVATE_IP=$(sudo ip netns exec myvpc-private ip addr show veth-ns-private | grep 'inet ' | awk '{print $2}' | cut -d'/' -f1)

# Test HTTP access between subnets
sudo ip netns exec myvpc-private curl http://$PUBLIC_IP:8000
sudo ip netns exec myvpc-public curl http://$PRIVATE_IP:8001
```

## Troubleshooting

### Common Issues

1. **Permission Denied**
   ```bash
   # Ensure running as root
   sudo ./vpcctl create-vpc --name test --cidr 10.0.0.0/16
   ```

2. **Bridge Already Exists**
   ```bash
   # Clean up existing VPC first
   sudo ./vpcctl delete-vpc --name existing-vpc
   ```

3. **No Internet Access from Public Subnet**
   ```bash
   # Check IP forwarding
   cat /proc/sys/net/ipv4/ip_forward  # Should be 1
   
   # Check iptables NAT rules
   sudo iptables -t nat -L POSTROUTING
   ```

4. **Cannot Ping Between Subnets**
   ```bash
   # Check bridge connectivity
   bridge link show
   
   # Check routing in namespace
   sudo ip netns exec myvpc-public ip route
   ```

### Debug Commands

```bash
# Show all network interfaces
ip link show

# Show routing tables
ip route show
sudo ip netns exec myvpc-public ip route show

# Show iptables rules
sudo iptables -L
sudo iptables -t nat -L

# Show bridge details
bridge link show
bridge fdb show
```

## Security Groups (Future Enhancement)

The `security-groups.json` file defines firewall rules:

```json
{
  "security_groups": [
    {
      "name": "web-sg",
      "subnet": "10.0.1.0/24",
      "ingress": [
        {"port": 80, "protocol": "tcp", "action": "allow"},
        {"port": 22, "protocol": "tcp", "action": "deny"}
      ]
    }
  ]
}
```

## Performance Considerations

- Each VPC uses one Linux bridge
- Each subnet uses one network namespace
- veth pairs have minimal overhead
- iptables rules are processed in order
- Bridge forwarding is handled in kernel space

## Limitations

- Single host implementation (no multi-host networking)
- No built-in load balancing
- Basic security group implementation
- No persistent storage for applications
- Limited to IPv4 addressing