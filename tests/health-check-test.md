
hxxxx@xx:~/Ironhack/Week3/LM3_03/ce-lab-load-balancer-health-checks$ curl http://$ALB_DNS/health

#Should return JSON:

{"status":"healthy","instance":"i-07ed4b4d4ff7386bc","az":"us-east-1a","uptime":3914.376949894}


#**Test 4: Simulate Instance Failure**

hxxx@xxx:~/Ironhack/Week3/LM3_03/ce-lab-load-balancer-health-checks$ # Stop one instance
aws ec2 stop-instances --instance-ids $INSTANCE_1

Wait 30 seconds for health check to mark unhealthy

sleep 30

# Check target health

aws elbv2 describe-target-health --target-group-arn $TG_ARN

# Should show instance 1 as unhealthy

# Test load distribution (should only use 2 instances now)

for i in {1..10}; do
  curl -s http://$ALB_DNS | grep "Instance:" | sed 's/.*Instance: //'

# Expected: Only 2 instances receive traffic

{
    "StoppingInstances": [
        {
            "InstanceId": "i-0a8fc9be38be6fa67",
            "CurrentState": {
                "Code": 64,
                "Name": "stopping"
            },
            "PreviousState": {
                "Code": 16,
                "Name": "running"
            }
        }
    ]
}

[1]+  Stopped                 aws ec2 stop-instances --instance-ids $INSTANCE_1

{
    "TargetHealthDescriptions": [
        {
            "Target": {
                "Id": "i-0a8fc9be38be6fa67",
                "Port": 80
            },
            "HealthCheckPort": "80",
            "TargetHealth": {
                "State": "unused",
                "Reason": "Target.InvalidState",
                "Description": "Target is in the stopped state"
            },
            "AdministrativeOverride": {
                "State": "no_override",
                "Reason": "AdministrativeOverride.NoOverride",
                "Description": "No override is currently active on target"
            }
        },
        {
            "Target": {
                "Id": "i-09c385136d6ddfb36",
                "Port": 80
            },
            "HealthCheckPort": "80",
            "TargetHealth": {
                "State": "healthy"
            },
            "AdministrativeOverride": {
                "State": "no_override",
                "Reason": "AdministrativeOverride.NoOverride",
                "Description": "No override is currently active on target"
            }
        },
        {
            "Target": {
                "Id": "i-07ed4b4d4ff7386bc",
                "Port": 80
            },
            "HealthCheckPort": "80",
            "TargetHealth": {
                "State": "healthy"
            },
            "AdministrativeOverride": {
                "State": "no_override",
                "Reason": "AdministrativeOverride.NoOverride",
                "Description": "No override is currently active on target"
            }
        }
    ]
}

[2]+  Stopped                 aws elbv2 describe-target-health --target-group-arn $TG_ARN
      5 i-07ed4b4d4ff7386bc


      5 i-09c385136d6ddfb36



**Test 5: Verify Failover**


# Restart stopped instance

aws ec2 start-instances --instance-ids $INSTANCE_1

# Wait for health check to mark healthy again

sleep 60

# Verify all 3 instances back in rotation

aws elbv2 describe-target-health --target-group-arn $TG_ARN
{
    "StartingInstances": [
        {
            "InstanceId": "i-0a8fc9be38be6fa67",
            "CurrentState": {
                "Code": 0,
                "Name": "pending"
            },
            "PreviousState": {
                "Code": 80,
                "Name": "stopped"
            }
        }
    ]
}

[3]+  Stopped                 aws ec2 start-instances --instance-ids $INSTANCE_1

{
    "TargetHealthDescriptions": [
        {
            "Target": {
                "Id": "i-0a8fc9be38be6fa67",
                "Port": 80
            },
            "HealthCheckPort": "80",
            "TargetHealth": {
                "State": "unhealthy",
                "Reason": "Target.FailedHealthChecks",
                "Description": "Health checks failed"
            },
            "AdministrativeOverride": {
                "State": "no_override",
                "Reason": "AdministrativeOverride.NoOverride",
                "Description": "No override is currently active on target"
            }
        },
        {
            "Target": {
                "Id": "i-09c385136d6ddfb36",
                "Port": 80
            },
            "HealthCheckPort": "80",
            "TargetHealth": {
                "State": "healthy"
            },
            "AdministrativeOverride": {
                "State": "no_override",
                "Reason": "AdministrativeOverride.NoOverride",
                "Description": "No override is currently active on target"
            }
        },
        {
            "Target": {
                "Id": "i-07ed4b4d4ff7386bc",
                "Port": 80
            },
            "HealthCheckPort": "80",
            "TargetHealth": {
                "State": "healthy"
            },
            "AdministrativeOverride": {
                "State": "no_override",
                "Reason": "AdministrativeOverride.NoOverride",
                "Description": "No override is currently active on target"
            }
        }
    ]
}

[4]+  Stopped                 aws elbv2 describe-target-health --target-group-arn $TG_ARN
