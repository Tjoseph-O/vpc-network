#!/bin/bash
# Basic functionality test

set -e

echo "=== Basic VPC Test ==="

# Cleanup first
sudo ../vpcctl delete-vpc --name testvpc 2>/dev/null || true

# Create VPC
echo "Creating VPC..."
sudo ../vpcctl create-vpc --name testvpc --cidr 10.99.0.0/16

# List VPCs
echo "Listing VPCs..."
sudo ../vpcctl list-vpcs

# Verify bridge exists
if ip link show br-testvpc &>/dev/null; then
    echo "✓ Bridge created successfully"
else
    echo "✗ Bridge not found"
    exit 1
fi

# Cleanup
echo "Cleaning up..."
sudo ../vpcctl delete-vpc --name testvpc

echo "=== Test passed ==="
