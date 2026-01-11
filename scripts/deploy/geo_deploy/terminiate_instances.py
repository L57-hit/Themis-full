import boto3
from botocore.exceptions import ClientError


class AWSError(Exception):
    def __init__(self, error):
        assert isinstance(error, ClientError)
        self.message = error.response["Error"]["Message"]
        self.code = error.response["Error"]["Code"]
        super().__init__(self.message)


def terminate_all_instances_in_region(region_name):
    """
    Terminates all running and pending EC2 instances in the specified AWS region.
    """
    print(f"Connecting to EC2 in region: {region_name}...")
    ec2_client = boto3.client("ec2", region_name=region_name)
    try:
        print("Fetching all running and pending instances...")
        # Describe all instances in the region
        response = ec2_client.describe_instances(
            Filters=[
                {"Name": "instance-state-name", "Values": ["running", "pending"]}
            ]
        )

        # Collect instance IDs
        instance_ids = [
            instance["InstanceId"]
            for reservation in response["Reservations"]
            for instance in reservation["Instances"]
        ]

        if not instance_ids:
            print(f"No running or pending instances found in region {region_name}.")
            return

        print(f"Terminating instances: {instance_ids}")
        # Terminate instances
        ec2_client.terminate_instances(InstanceIds=instance_ids)
        print(f"Successfully sent terminate request for instances in {region_name}.")
    except ClientError as e:
        raise AWSError(e)


if __name__ == "__main__":
    # Specify the AWS regions
    regions = ["us-east-1", "ap-northeast-2", "ca-central-1", "eu-west-2", "us-west-2",]
    for region in regions:
        try:
            terminate_all_instances_in_region(region)
        except AWSError as e:
            print(f"An error occurred in region {region}: {e.message}")

