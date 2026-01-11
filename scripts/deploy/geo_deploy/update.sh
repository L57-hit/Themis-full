#!/bin/bash

# Define the path to the file containing the IP addresses
pub_dns1="pub_ip.txt"

# Define the SSH options
ssh_options="-o StrictHostKeyChecking=no"

# Define the path to your local PEM file
pem_file1="/home/lty/Fairness/Themis-code/libhotstuff/scripts/deploy/geo_deploy/lty57.pem"

# Define the commands to run on each server
command0="sudo apt-get update"
command1="chmod 640 ~/.ssh/authorized_keys"


# Update and set permissions in parallel
while read ip_address; do
    echo "Updating packages on $ip_address..."
    ssh $ssh_options -i "$pem_file1" ubuntu@$ip_address "$command0" &
done < "$pub_dns1"
wait

while read ip_address; do
    echo "Setting permissions on $ip_address..."
    ssh $ssh_options -i "$pem_file1" ubuntu@$ip_address "$command1" &
done < "$pub_dns1"
wait


echo "All commands executed successfully."

