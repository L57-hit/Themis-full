#!/bin/bash

# Run the Python script to launch instances
echo "Launching instances..."
python3 launch_instances.py

# Run the script to retrieve public IPs
echo "Retrieving public IPs..."
./get_pub_ip.sh

# Run the script to update known hosts
echo "Updating known hosts..."
./get_known_hosts.sh

echo "All tasks completed successfully!"

