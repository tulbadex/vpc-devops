# VPC Project Makefile
# Provides convenient commands for VPC management

.PHONY: help install test demo clean setup-deps

# Default target
help:
	@echo "VPC Project - Available Commands:"
	@echo ""
	@echo "  make install     - Install dependencies and setup"
	@echo "  make test        - Run comprehensive VPC tests"
	@echo "  make demo        - Run demo with sample VPCs"
	@echo "  make clean       - Clean up all VPC resources"
	@echo "  make setup-deps  - Install required system dependencies"
	@echo "  make check       - Check system requirements"
	@echo ""
	@echo "Examples:"
	@echo "  sudo make test   - Run full test suite"
	@echo "  sudo make demo   - Quick demonstration"
	@echo "  sudo make clean  - Clean up everything"

# Install and setup
install: setup-deps
	@echo "Setting up VPC project..."
	@chmod +x vpcctl test-vpc.sh cleanup.sh
	@mkdir -p /tmp/vpc-state
	@echo "✅ VPC project setup complete"

# Setup system dependencies
setup-deps:
	@echo "Checking system dependencies..."
	@which ip >/dev/null || (echo "❌ 'ip' command not found. Install iproute2" && exit 1)
	@which iptables >/dev/null || (echo "❌ 'iptables' command not found. Install iptables" && exit 1)
	@which bridge >/dev/null || (echo "❌ 'bridge' command not found. Install bridge-utils" && exit 1)
	@which python3 >/dev/null || (echo "❌ 'python3' not found. Install python3" && exit 1)
	@echo "✅ All dependencies found"

# Check system requirements
check:
	@echo "System Requirements Check:"
	@echo "========================="
	@echo -n "Root privileges: "
	@if [ "$$(id -u)" -eq 0 ]; then echo "✅ Running as root"; else echo "❌ Need root (use sudo)"; fi
	@echo -n "Python 3: "
	@python3 --version 2>/dev/null && echo "✅" || echo "❌ Not found"
	@echo -n "ip command: "
	@which ip >/dev/null && echo "✅ Found" || echo "❌ Not found"
	@echo -n "iptables: "
	@which iptables >/dev/null && echo "✅ Found" || echo "❌ Not found"
	@echo -n "bridge utils: "
	@which bridge >/dev/null && echo "✅ Found" || echo "❌ Not found"
	@echo -n "Network namespaces support: "
	@if [ -d /var/run/netns ] || mkdir -p /var/run/netns 2>/dev/null; then echo "✅ Supported"; else echo "❌ Not supported"; fi

# Run comprehensive tests
test: check
	@echo "Running VPC comprehensive tests..."
	@./test-vpc.sh

# Run quick demo
demo: check
	@echo "Running VPC demo..."
	@echo "Creating demo VPC..."
	@./vpcctl create-vpc --name demo --cidr 10.99.0.0/16 || true
	@./vpcctl add-subnet --vpc demo --name web --cidr 10.99.1.0/24 --type public || true
	@./vpcctl add-subnet --vpc demo --name db --cidr 10.99.2.0/24 --type private || true
	@echo ""
	@echo "Demo VPC created! Try these commands:"
	@echo "  sudo ./vpcctl list-vpcs"
	@echo "  sudo ./vpcctl test-connectivity --vpc demo"
	@echo "  sudo ./vpcctl delete-vpc --name demo"

# Clean up all resources
clean:
	@echo "Cleaning up all VPC resources..."
	@./cleanup.sh

# Create example VPC
example: check
	@echo "Creating example VPC setup..."
	@./vpcctl create-vpc --name example --cidr 10.0.0.0/16
	@./vpcctl add-subnet --vpc example --name public --cidr 10.0.1.0/24 --type public
	@./vpcctl add-subnet --vpc example --name private --cidr 10.0.2.0/24 --type private
	@./vpcctl deploy-app --vpc example --subnet public --app python-http --port 8000
	@./vpcctl deploy-app --vpc example --subnet private --app python-http --port 8001
	@echo ""
	@echo "Example VPC created with applications!"
	@echo "Public subnet HTTP server: http://10.0.1.1:8000"
	@echo "Private subnet HTTP server: http://10.0.2.1:8001 (internal only)"
	@echo ""
	@echo "Test with:"
	@echo "  sudo ip netns exec example-public curl http://10.0.2.1:8001"
	@echo "  sudo ip netns exec example-private curl http://10.0.1.1:8000"

# Show current VPC status
status:
	@echo "Current VPC Status:"
	@echo "=================="
	@echo "VPCs:"
	@./vpcctl list-vpcs 2>/dev/null || echo "  No VPCs found"
	@echo ""
	@echo "Network Namespaces:"
	@ip netns list | grep -E "(vpc|test)" || echo "  No VPC namespaces"
	@echo ""
	@echo "VPC Bridges:"
	@ip link show type bridge | grep "vpc-" || echo "  No VPC bridges"
	@echo ""
	@echo "veth Interfaces:"
	@ip link show | grep "veth-" | wc -l | xargs echo "  Count:"

# Development helpers
dev-setup: install
	@echo "Setting up development environment..."
	@echo "Creating test VPCs for development..."
	@./vpcctl create-vpc --name dev1 --cidr 10.10.0.0/16 || true
	@./vpcctl add-subnet --vpc dev1 --name web --cidr 10.10.1.0/24 --type public || true
	@./vpcctl create-vpc --name dev2 --cidr 10.20.0.0/16 || true
	@./vpcctl add-subnet --vpc dev2 --name app --cidr 10.20.1.0/24 --type public || true
	@echo "Development VPCs created: dev1, dev2"

# Lint and validate
lint:
	@echo "Validating scripts..."
	@python3 -m py_compile vpcctl
	@bash -n test-vpc.sh cleanup.sh
	@echo "✅ All scripts are valid"

# Show logs (if implemented)
logs:
	@echo "VPC Operation Logs:"
	@echo "=================="
	@if [ -f /tmp/vpc.log ]; then tail -20 /tmp/vpc.log; else echo "No logs found"; fi