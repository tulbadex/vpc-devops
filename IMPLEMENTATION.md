# VPC Implementation Details

This document explains the technical implementation of the Linux VPC system.

## Architecture Overview

The VPC implementation uses Linux networking primitives to recreate AWS VPC functionality:

```
Host System
├── VPC 1 (Bridge: vpc-vpc1)
│   ├── Public Subnet (Namespace: vpc1-public)
│   │   ├── veth pair: veth-vpc1-public <-> veth-ns-public
│   │   ├── IP: 10.0.1.1/24
│   │   └── NAT: iptables MASQUERADE
│   └── Private Subnet (Namespace: vpc1-private)
│       ├── veth pair: veth-vpc1-private <-> veth-ns-private
│       ├── IP: 10.0.2.1/24
│       └── No NAT (internal only)
└── VPC 2 (Bridge: vpc-vpc2)
    └── Isolated from VPC 1
```

## Core Components

### 1. Network Namespaces (Subnets)

Each subnet is implemented as a Linux network namespace:

```bash
# Create namespace
ip netns add vpc1-public

# Execute commands in namespace
ip netns exec vpc1-public <command>
```

**Benefits:**
- Complete network isolation
- Independent routing tables
- Separate network interfaces
- Process isolation

### 2. Linux Bridges (VPC Router)

Each VPC uses a Linux bridge as the central router:

```bash
# Create bridge
ip link add vpc-vpc1 type bridge
ip link set vpc-vpc1 up

# Assign gateway IP
ip addr add 10.0.0.1/16 dev vpc-vpc1
```

**Functions:**
- Layer 2 switching between subnets
- Gateway for subnet routing
- Central point for traffic control

### 3. veth Pairs (Virtual Network Interfaces)

Connect namespaces to bridges:

```bash
# Create veth pair
ip link add veth-vpc1-public type veth peer name veth-ns-public

# Move one end to namespace
ip link set veth-ns-public netns vpc1-public

# Connect other end to bridge
ip link set veth-vpc1-public master vpc-vpc1
```

**Characteristics:**
- Bidirectional virtual ethernet
- Zero-copy packet forwarding
- Kernel-space switching

### 4. Routing Configuration

#### Subnet Routing
```bash
# In namespace: route to VPC gateway
ip netns exec vpc1-public ip route add default via 10.0.0.1

# Host: route to subnet via bridge
ip route add 10.0.1.0/24 dev vpc-vpc1
```

#### Inter-subnet Communication
Traffic flow: `Subnet A -> Bridge -> Subnet B`

1. Packet leaves namespace via veth
2. Bridge forwards based on MAC table
3. Packet enters target namespace via veth

### 5. NAT Implementation

Public subnets get internet access via NAT:

```bash
# Enable IP forwarding
echo 1 > /proc/sys/net/ipv4/ip_forward

# NAT rule for outbound traffic
iptables -t nat -A POSTROUTING -s 10.0.1.0/24 -o eth0 -j MASQUERADE

# Forward rules
iptables -A FORWARD -i vpc-vpc1 -o eth0 -j ACCEPT
iptables -A FORWARD -i eth0 -o vpc-vpc1 -m state --state RELATED,ESTABLISHED -j ACCEPT
```

## State Management

### VPC State File Structure

```json
{
  "name": "myvpc",
  "cidr": "10.0.0.0/16",
  "bridge": "vpc-myvpc",
  "gateway_ip": "10.0.0.1",
  "subnets": {
    "public": {
      "cidr": "10.0.1.0/24",
      "type": "public",
      "namespace": "myvpc-public",
      "veth_host": "veth-myvpc-public",
      "veth_ns": "veth-ns-public",
      "ip": "10.0.1.1"
    }
  },
  "created": true
}
```

### State Persistence

- State files stored in `/tmp/vpc-state/`
- JSON format for easy parsing
- Enables idempotent operations
- Supports cleanup and recovery

## Network Flow Analysis

### Packet Flow: Subnet A to Subnet B

1. **Application** sends packet in namespace A
2. **Namespace routing** forwards to default gateway
3. **veth pair** carries packet to host
4. **Bridge** switches packet based on destination MAC
5. **veth pair** delivers packet to namespace B
6. **Application** receives packet in namespace B

### Packet Flow: Public Subnet to Internet

1. **Application** sends packet in public namespace
2. **Namespace routing** forwards to VPC gateway
3. **veth pair** carries packet to host
4. **Bridge** forwards to host routing
5. **Host routing** forwards to default interface
6. **iptables NAT** translates source IP
7. **Physical interface** sends packet to internet

### Packet Flow: Internet to Public Subnet (Response)

1. **Physical interface** receives response packet
2. **iptables NAT** translates destination IP back
3. **Host routing** forwards to bridge
4. **Bridge** switches to correct veth
5. **veth pair** delivers to namespace
6. **Application** receives response

## Security Implementation

### VPC Isolation

VPCs are isolated by:
- Separate bridges (no cross-bridge routing)
- Independent IP ranges
- No shared network namespaces
- Separate iptables chains (future)

### Subnet Security

- Private subnets have no NAT rules
- Public subnets have controlled NAT
- All traffic goes through bridge (monitoring point)
- iptables rules can filter per-subnet

### Security Groups (Planned)

```bash
# Example: Block SSH to private subnet
iptables -A FORWARD -d 10.0.2.0/24 -p tcp --dport 22 -j DROP

# Example: Allow HTTP to public subnet
iptables -A FORWARD -d 10.0.1.0/24 -p tcp --dport 80 -j ACCEPT
```

## Performance Characteristics

### Throughput
- veth pairs: ~10-40 Gbps (depending on hardware)
- Bridge forwarding: Hardware-accelerated
- Namespace switching: Minimal overhead

### Latency
- veth traversal: ~1-5 microseconds
- Bridge lookup: ~0.1 microseconds
- Namespace context switch: ~1 microsecond

### Scalability
- Namespaces: Limited by kernel (typically 32k+)
- Bridges: Limited by memory and FDB size
- veth pairs: Limited by file descriptors

## Error Handling

### Resource Cleanup

The implementation ensures proper cleanup:

```python
def delete_vpc(self, name):
    # Delete in reverse order of creation
    for subnet in subnets:
        # 1. Delete namespace (auto-removes veth end)
        run_cmd(f"ip netns del {namespace}")
        
        # 2. Delete host veth (if still exists)
        run_cmd(f"ip link del {veth_host}", check=False)
    
    # 3. Delete bridge
    run_cmd(f"ip link del {bridge}")
    
    # 4. Clean iptables rules
    cleanup_iptables()
    
    # 5. Remove state file
    delete_state_file()
```

### Idempotent Operations

- Check resource existence before creation
- Use `check=False` for cleanup operations
- Validate state before operations
- Handle partial failures gracefully

## Debugging and Monitoring

### Network Inspection Commands

```bash
# Show all network namespaces
ip netns list

# Show bridge details
bridge link show
bridge fdb show

# Show routing in namespace
ip netns exec vpc1-public ip route

# Show iptables rules
iptables -L -v -n
iptables -t nat -L -v -n

# Monitor traffic
tcpdump -i vpc-vpc1
ip netns exec vpc1-public tcpdump -i veth-ns-public
```

### Logging

The CLI tool provides comprehensive logging:
- All commands executed
- Resource creation/deletion
- Error messages with context
- State changes

## Limitations and Future Enhancements

### Current Limitations

1. **Single Host**: No multi-host networking
2. **IPv4 Only**: No IPv6 support
3. **Basic Security**: Limited firewall rules
4. **No Persistence**: Applications don't survive reboot
5. **No Load Balancing**: Single point of failure

### Planned Enhancements

1. **VPC Peering**: Connect VPCs with controlled routing
2. **Security Groups**: Full iptables-based firewall
3. **Route Tables**: Custom routing per subnet
4. **DHCP**: Dynamic IP assignment
5. **DNS**: Internal name resolution
6. **Monitoring**: Traffic statistics and logging

## Testing Strategy

### Unit Tests
- VPC creation/deletion
- Subnet management
- State persistence
- Error handling

### Integration Tests
- End-to-end connectivity
- NAT functionality
- VPC isolation
- Application deployment

### Performance Tests
- Throughput measurement
- Latency testing
- Resource usage monitoring
- Scalability limits

## Comparison with Cloud VPCs

| Feature | AWS VPC | Linux VPC | Status |
|---------|---------|-----------|---------|
| Subnets | ✅ | ✅ | Complete |
| Routing | ✅ | ✅ | Complete |
| NAT Gateway | ✅ | ✅ | Complete |
| Security Groups | ✅ | 🔄 | Planned |
| VPC Peering | ✅ | 🔄 | Planned |
| Multi-AZ | ✅ | ❌ | Not applicable |
| Load Balancer | ✅ | ❌ | Future |
| VPN Gateway | ✅ | ❌ | Future |

This implementation provides a solid foundation for understanding VPC concepts and can be extended for production use cases.