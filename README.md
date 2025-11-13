# VPC Implementation on Linux

A complete Virtual Private Cloud (VPC) implementation using Linux networking primitives.

## Overview

This project recreates AWS VPC functionality using:
- Network namespaces (subnets)
- Linux bridges (VPC router)
- veth pairs (virtual network interfaces)
- iptables (security groups/firewall)
- Routing tables (inter-subnet communication)
- NAT (internet gateway)

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        VPC (10.0.0.0/16)                   │
│  ┌─────────────────┐                ┌─────────────────┐     │
│  │  Public Subnet  │                │ Private Subnet  │     │
│  │  (10.0.1.0/24)  │                │ (10.0.2.0/24)   │     │
│  │                 │                │                 │     │
│  │   [Web Server]  │                │   [Database]    │     │
│  └─────────────────┘                └─────────────────┘     │
│           │                                   │             │
│           └─────────────┬─────────────────────┘             │
│                         │                                   │
│                  ┌─────────────┐                            │
│                  │   Bridge    │                            │
│                  │ (VPC Router)│                            │
│                  └─────────────┘                            │
│                         │                                   │
└─────────────────────────┼───────────────────────────────────┘
                          │
                    ┌─────────────┐
                    │ NAT Gateway │
                    │  (Internet) │
                    └─────────────┘
```

## Requirements

- Linux system with root privileges
- Python 3.6+ or Bash
- Standard Linux networking tools: `ip`, `iptables`, `bridge`

## Quick Start

```bash
# Check system requirements
sudo make check

# Create VPC
sudo ./vpcctl create-vpc --name myvpc --cidr 10.0.0.0/16

# Add subnets
sudo ./vpcctl add-subnet --vpc myvpc --name public --cidr 10.0.1.0/24 --type public
sudo ./vpcctl add-subnet --vpc myvpc --name private --cidr 10.0.2.0/24 --type private

# Deploy applications
sudo ./vpcctl deploy-app --vpc myvpc --subnet public --app nginx --port 80
sudo ./vpcctl deploy-app --vpc myvpc --subnet private --app python-http --port 8000

# Test connectivity
sudo ./vpcctl test-connectivity --vpc myvpc

# Clean up
sudo ./vpcctl delete-vpc --name myvpc
```

## Features

- ✅ VPC creation with custom CIDR blocks
- ✅ Public and private subnets
- ✅ Inter-subnet routing within VPC
- ✅ NAT gateway for public subnet internet access
- ✅ VPC isolation (multiple VPCs cannot communicate)
- ✅ VPC peering for controlled inter-VPC communication
- ✅ Security groups with JSON policy files
- ✅ Application deployment and testing
- ✅ Complete cleanup and resource management

## Usage Examples

See [USAGE.md](USAGE.md) for detailed examples and testing scenarios.

## Implementation Details

See [IMPLEMENTATION.md](IMPLEMENTATION.md) for technical details and architecture decisions.