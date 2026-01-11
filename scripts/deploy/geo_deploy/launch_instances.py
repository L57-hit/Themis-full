import boto3
from botocore.exceptions import ClientError
from collections import OrderedDict
from time import sleep

class AWSError(Exception):
    def __init__(self, error):
        assert isinstance(error, ClientError)
        self.message = error.response["Error"]["Message"]
        self.code = error.response["Error"]["Code"]
        super().__init__(self.message)


class InstanceManager:
    def __init__(self, regions, key_name, security_group, instance_type):
        self.regions = regions
        self.key_name = key_name
        self.security_group = security_group
        self.instance_type = instance_type
        self.clients = OrderedDict({region: boto3.client("ec2", region_name=region) for region in regions})

    def _create_security_group(self, client, region):
        try:
            response = client.describe_security_groups(GroupNames=[self.security_group])
            print(f"Security group '{self.security_group}' already exists in {region}.")
        except ClientError as e:
            if e.response["Error"]["Code"] == "InvalidGroup.NotFound":
                print(f"Creating security group '{self.security_group}' in {region}...")
                client.create_security_group(
                    Description="Security group for fairness instances",
                    GroupName=self.security_group,
                )
                client.authorize_security_group_ingress(
                    GroupName=self.security_group,
                    IpPermissions=[
                        {
                            "IpProtocol": "-1",  # Allow all traffic
                            "IpRanges": [{"CidrIp": "0.0.0.0/0", "Description": "Allow all"}],
                        },
                    ],
                )
                print(f"Security group '{self.security_group}' created in {region}.")
            else:
                raise AWSError(e)

    def _get_ami(self, client):
        response = client.describe_images(
            Filters=[
                {
                    "Name": "description",
                    "Values": [
                        "Canonical, Ubuntu, 22.04 LTS, amd64 jammy image build on 2024-09-27"
                    ],
                }
            ]
        )
        return response["Images"][0]["ImageId"]

    def create_instances(self, instances_per_region):
        for region, client in self.clients.items():
            try:
                # Ensure security group exists
                self._create_security_group(client, region)

                # Get AMI ID for the region
                ami_id = self._get_ami(client)
                print(f"Using AMI ID {ami_id} for region {region}.")

                # Launch instances
                print(f"Launching {instances_per_region} instances in {region}...")
                client.run_instances(
                    ImageId=ami_id,
                    InstanceType=self.instance_type,
                    KeyName=self.key_name,
                    MaxCount=instances_per_region,
                    MinCount=instances_per_region,
                    SecurityGroups=[self.security_group],
                    TagSpecifications=[
                        {
                            "ResourceType": "instance",
                            "Tags": [{"Key": "Name", "Value": "LBFT"}],
                        }
                    ],
                    EbsOptimized=True,
                    BlockDeviceMappings=[
                        {
                            "DeviceName": "/dev/sda1",
                            "Ebs": {
                                "VolumeType": "gp2",
                                "VolumeSize": 10,
                                "DeleteOnTermination": True,
                            },
                        }
                    ],
                )
                print(f"Successfully launched {instances_per_region} instances in {region}.")
            except ClientError as e:
                raise AWSError(e)


if __name__ == "__main__":
    # Configuration
    regions = ["us-east-1", "ap-northeast-2", "ca-central-1", "eu-west-2", "us-west-2",]
    key_name = "lty57"
    security_group = "bft-fairness"
    instance_type = "t3.small"
    instances_per_region = 2  # Adjust the number of instances per region as needed

    manager = InstanceManager(regions, key_name, security_group, instance_type)
    manager.create_instances(instances_per_region)

