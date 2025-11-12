#!/bin/bash
# Phase 3: NAT Gateway & Internet Access Test

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VPCCTL="$SCRIPT_DIR/../vpcctl"

# CHANGE THIS to your internet interface
INTERNET_INTERFACE="enx806d9708f1ee"  # Change to wlan0, ens33, etc. as needed

echo "=================================="
echo "Phase 3: NAT Gateway Testing"
echo "=================================="
echo "Using interface: $INTERNET_INTERFACE"
echo ""

# Cleanup
echo "[1] Cleaning up..."
sudo $VPCCTL delete-vpc --name phase3-test 2>/dev/null || true

# Create VPC
echo "[2] Creating VPC..."
sudo $VPCCTL create-vpc --name phase3-test --cidr 10.30.0.0/16

# Create public subnet
echo "[3] Creating public subnet..."
sudo $VPCCTL create-subnet --vpc phase3-test --name public --cidr 10.30.1.0/24 --type public

# Create private subnet
echo "[4] Creating private subnet..."
sudo $VPCCTL create-subnet --vpc phase3-test --name private --cidr 10.30.2.0/24 --type private

# List subnets (should show types)
echo "[5] Listing subnets..."
sudo $VPCCTL list-subnets --vpc phase3-test

# Enable NAT
echo "[6] Enabling NAT gateway..."
sudo $VPCCTL enable-nat --vpc phase3-test --interface $INTERNET_INTERFACE

# Test: Public subnet SHOULD have internet
echo "[7] Testing internet from PUBLIC subnet..."
echo "  Pinging 8.8.8.8..."
if sudo $VPCCTL exec --vpc phase3-test --subnet public --command "ping -c 3 8.8.8.8"; then
    echo "  ✓ Public subnet has internet access"
else
    echo "  ✗ Public subnet cannot reach internet"
fi

echo "  Testing DNS resolution..."
if sudo $VPCCTL exec --vpc phase3-test --subnet public --command "ping -c 2 google.com"; then
    echo "  ✓ DNS resolution works"
else
    echo "  ✗ DNS resolution failed"
fi

# Test: Private subnet should also have internet (in this basic setup)
# In a real AWS VPC, private subnets wouldn't have internet unless via NAT instance
echo "[8] Testing internet from PRIVATE subnet..."
if sudo $VPCCTL exec --vpc phase3-test --subnet private --command "ping -c 3 8.8.8.8"; then
    echo "  ✓ Private subnet has internet (via NAT)"
    echo "  Note: In production, you'd block this with iptables rules"
else
    echo "  ✗ Private subnet cannot reach internet"
fi

# Test inter-subnet communication still works
echo "[9] Testing inter-subnet communication..."
sudo $VPCCTL test --vpc phase3-test --subnet public --target 10.30.2.2

# Cleanup
echo "[10] Cleaning up..."
sudo $VPCCTL disable-nat --vpc phase3-test
sudo $VPCCTL delete-vpc --name phase3-test

echo "=================================="
echo "✓ Phase 3 tests completed!"
echo "=================================="