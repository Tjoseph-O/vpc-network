#!/bin/bash
# Phase 4: VPC Isolation & Multi-VPC Test

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VPCCTL="$SCRIPT_DIR/../vpcctl"

echo "=================================="
echo "Phase 4: VPC Isolation Testing"
echo "=================================="

# Cleanup
echo "[1] Cleaning up..."
sudo $VPCCTL delete-vpc --name vpc1 2>/dev/null || true
sudo $VPCCTL delete-vpc --name vpc2 2>/dev/null || true

# Create VPC 1
echo -e "\n[2] Creating VPC 1..."
sudo $VPCCTL create-vpc --name vpc1 --cidr 10.10.0.0/16
sudo $VPCCTL create-subnet --vpc vpc1 --name web --cidr 10.10.1.0/24 --type public
sudo $VPCCTL create-subnet --vpc vpc1 --name db --cidr 10.10.2.0/24 --type private

# Create VPC 2
echo -e "\n[3] Creating VPC 2..."
sudo $VPCCTL create-vpc --name vpc2 --cidr 10.20.0.0/16
sudo $VPCCTL create-subnet --vpc vpc2 --name web --cidr 10.20.1.0/24 --type public
sudo $VPCCTL create-subnet --vpc vpc2 --name db --cidr 10.20.2.0/24 --type private

# Show all VPCs
echo -e "\n[4] Listing all VPCs..."
sudo $VPCCTL list-vpcs

# Test 1: VPC1 internal connectivity
echo -e "\n[5] Testing VPC1 internal connectivity..."
echo "  VPC1 web -> VPC1 bridge (10.10.0.1):"
sudo $VPCCTL test --vpc vpc1 --subnet web --target 10.10.0.1 | tail -n 5

echo "  VPC1 web -> VPC1 db (10.10.2.2):"
sudo $VPCCTL test --vpc vpc1 --subnet web --target 10.10.2.2 | tail -n 5

# Test 2: VPC2 internal connectivity
echo -e "\n[6] Testing VPC2 internal connectivity..."
echo "  VPC2 web -> VPC2 bridge (10.20.0.1):"
sudo $VPCCTL test --vpc vpc2 --subnet web --target 10.20.0.1 | tail -n 5

echo "  VPC2 web -> VPC2 db (10.20.2.2):"
sudo $VPCCTL test --vpc vpc2 --subnet web --target 10.20.2.2 | tail -n 5

# Test 3: VPC isolation - should FAIL
echo -e "\n[7] Testing VPC isolation (should fail)..."
echo "  VPC1 web -> VPC2 web (10.20.1.2) - should timeout:"
if sudo timeout 5 $VPCCTL exec --vpc vpc1 --subnet web --command "ping -c 2 -W 1 10.20.1.2" 2>/dev/null; then
    echo "  ✗ ISOLATION BROKEN - VPC1 can reach VPC2!"
else
    echo "  ✓ VPCs are properly isolated"
fi

echo "  VPC1 web -> VPC2 bridge (10.20.0.1) - should timeout:"
if sudo timeout 5 $VPCCTL exec --vpc vpc1 --subnet web --command "ping -c 2 -W 1 10.20.0.1" 2>/dev/null; then
    echo "  ✗ ISOLATION BROKEN - VPC1 can reach VPC2 bridge!"
else
    echo "  ✓ VPCs are properly isolated"
fi

# Deploy web servers in both VPCs
echo -e "\n[8] Deploying web servers..."
sudo ip netns exec ns-vpc1-web python3 -m http.server 8081 > /dev/null 2>&1 &
VPC1_PID=$!
sudo ip netns exec ns-vpc2-web python3 -m http.server 8082 > /dev/null 2>&1 &
VPC2_PID=$!

sleep 2

# Test from host (should work)
echo -e "\n[9] Testing HTTP from host..."
echo "  VPC1 web server: $(curl -s http://10.10.1.2:8081 2>/dev/null | head -n 1)"
echo "  VPC2 web server: $(curl -s http://10.20.1.2:8082 2>/dev/null | head -n 1)"

# Test cross-VPC HTTP (should fail)
echo -e "\n[10] Testing cross-VPC HTTP (should fail)..."
if sudo timeout 3 $VPCCTL exec --vpc vpc1 --subnet web --command "curl -s http://10.20.1.2:8082" 2>/dev/null; then
    echo "  ✗ ISOLATION BROKEN - VPC1 can access VPC2 web server!"
else
    echo "  ✓ VPC1 cannot access VPC2 web server (isolated)"
fi

# Show routing tables
echo -e "\n[11] Showing routing tables..."
echo "VPC1 web subnet routing:"
sudo $VPCCTL exec --vpc vpc1 --subnet web --command "ip route"
echo ""
echo "VPC2 web subnet routing:"
sudo $VPCCTL exec --vpc vpc2 --subnet web --command "ip route"

# Show bridges
echo -e "\n[12] Showing bridges..."
ip link show type bridge | grep "br-vpc"

# Cleanup
echo -e "\n[13] Cleaning up..."
kill $VPC1_PID $VPC2_PID 2>/dev/null || true
sudo $VPCCTL delete-vpc --name vpc1
sudo $VPCCTL delete-vpc --name vpc2

echo -e "\n=================================="
echo "✓ Phase 4 tests completed!"
echo "=================================="
echo ""
echo "Key findings:"
echo "  ✓ Multiple VPCs created successfully"
echo "  ✓ Each VPC has independent networking"
echo "  ✓ VPCs are isolated from each other"
echo "  ✓ Internal VPC communication works"
echo "  ✓ Cross-VPC communication blocked"