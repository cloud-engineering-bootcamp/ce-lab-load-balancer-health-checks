# Lab Solution: M3.03 — Create a Load Balancer with Health Checks

**Name:** Hafiz Abdul Quddus
**Date:** 24 July 2026

---

## Lab Objective

In this lab, I created:

- Three EC2 web servers
- Two security groups
- One target group
- One internet-facing Application Load Balancer
- One HTTP listener
- Health checks using the `/health` endpoint
- Load-balancing and failure-recovery tests

---

## Prerequisites (Configured from README.md file)

The following environment variables must already be configured:

```bash
export VPC_ID_ALB="vpc-xxxxxxxxxxxxxxxxx"
export PRIVATE_SUBNET_1="subnet-xxxxxxxxxxxxxxxxx"
export PRIVATE_SUBNET_2="subnet-xxxxxxxxxxxxxxxxx"
export PUBLIC_SUBNET_1="subnet-040508cf0da3bfd01"
export PUBLIC_SUBNET_2="subnet-06319da9b53eb202e"
```

Verify them before continuing:

```bash
echo "$VPC_ID_ALB"
echo "$PRIVATE_SUBNET_1"
echo "$PRIVATE_SUBNET_2"
echo "$PUBLIC_SUBNET_1"
echo "$PUBLIC_SUBNET_2"
```

The EC2 key pair used in this lab was:

```text
bootcamp-week2-key
```

The user-data file was stored in the current lab directory:

```text
userdata.sh
```

Verify that it exists:

```bash
ls -l userdata.sh
```

---

# Part 1: Prepare the Web Server Script

The `userdata.sh` script installs Node.js, creates a web application, starts the application on port `80`, and exposes a health-check endpoint:

```text
/health
```

Because the EC2 instances require IMDSv2, the script must request an IMDSv2 token before retrieving the Instance ID and Availability Zone.

The user-data file is passed to EC2 using:

```bash
--user-data file://userdata.sh
```

`file://userdata.sh` means that the AWS CLI reads `userdata.sh` from the current working directory.

---

# Part 2: Create Security Groups

## 2.1 Create the ALB Security Group

The Application Load Balancer security group allows inbound HTTP traffic from the internet.

```bash
ALB_SG=$(aws ec2 create-security-group \
  --group-name alb-sg \
  --description "Security group for Application Load Balancer" \
  --vpc-id "$VPC_ID_ALB" \
  --query 'GroupId' \
  --output text)

echo "ALB Security Group: $ALB_SG"
```

Allow inbound HTTP traffic on port `80` from anywhere:

```bash
aws ec2 authorize-security-group-ingress \
  --group-id "$ALB_SG" \
  --protocol tcp \
  --port 80 \
  --cidr 0.0.0.0/0
```

---

## 2.2 Create the Web Server Security Group

The web-server security group allows HTTP traffic only from the ALB security group.

```bash
WEB_SG=$(aws ec2 create-security-group \
  --group-name web-servers-sg \
  --description "Security group for web servers" \
  --vpc-id "$VPC_ID_ALB" \
  --query 'GroupId' \
  --output text)

echo "Web Server Security Group: $WEB_SG"
```

Allow inbound HTTP traffic from the ALB security group:

```bash
aws ec2 authorize-security-group-ingress \
  --group-id "$WEB_SG" \
  --protocol tcp \
  --port 80 \
  --source-group "$ALB_SG"
```

---

# Part 3: Launch EC2 Instances

## 3.1 Retrieve the Latest Amazon Linux 2023 AMI

An **Amazon Machine Image (AMI)** is a template used to launch an EC2 instance.

An AMI contains:

- An operating system
- Preinstalled software
- Configuration information

An EC2 instance is a running virtual machine created from an AMI.

Retrieve the latest Amazon Linux 2023 AMI for the current AWS Region:

```bash
export AMI_ID=$(aws ssm get-parameter \
  --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --query 'Parameter.Value' \
  --output text)

echo "AMI ID: $AMI_ID"
```

---

## 3.2 Launch Instance 1 in Availability Zone A

```bash
INSTANCE_1=$(aws ec2 run-instances \
  --image-id "$AMI_ID" \
  --instance-type t3.micro \
  --key-name bootcamp-week2-key \
  --security-group-ids "$WEB_SG" \
  --subnet-id "$PRIVATE_SUBNET_1" \
  --user-data file://userdata.sh \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=web-server-1a}]' \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "Instance 1: $INSTANCE_1"
```

---

## 3.3 Launch Instance 2 in Availability Zone A

```bash
INSTANCE_2=$(aws ec2 run-instances \
  --image-id "$AMI_ID" \
  --instance-type t3.micro \
  --key-name bootcamp-week2-key \
  --security-group-ids "$WEB_SG" \
  --subnet-id "$PRIVATE_SUBNET_1" \
  --user-data file://userdata.sh \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=web-server-1a-2}]' \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "Instance 2: $INSTANCE_2"
```

---

## 3.4 Launch Instance 3 in Availability Zone B

```bash
INSTANCE_3=$(aws ec2 run-instances \
  --image-id "$AMI_ID" \
  --instance-type t3.micro \
  --key-name bootcamp-week2-key \
  --security-group-ids "$WEB_SG" \
  --subnet-id "$PRIVATE_SUBNET_2" \
  --user-data file://userdata.sh \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=web-server-1b}]' \
  --query 'Instances[0].InstanceId' \
  --output text)

echo "Instance 3: $INSTANCE_3"
```

Wait until all instances are running:

```bash
aws ec2 wait instance-running \
  --instance-ids "$INSTANCE_1" "$INSTANCE_2" "$INSTANCE_3"
```

Display the instances:

```bash
aws ec2 describe-instances \
  --instance-ids "$INSTANCE_1" "$INSTANCE_2" "$INSTANCE_3" \
  --query 'Reservations[].Instances[].[InstanceId,State.Name,Placement.AvailabilityZone,PrivateIpAddress]' \
  --output table
```

---

# Part 4: Create the Target Group

## 4.1 Create the Target Group

The target group forwards HTTP traffic to the EC2 instances on port `80`.

It checks the `/health` endpoint every 10 seconds.

```bash
TG_ARN=$(aws elbv2 create-target-group \
  --name web-servers-tg \
  --protocol HTTP \
  --port 80 \
  --vpc-id "$VPC_ID_ALB" \
  --health-check-protocol HTTP \
  --health-check-path /health \
  --health-check-interval-seconds 10 \
  --health-check-timeout-seconds 5 \
  --healthy-threshold-count 2 \
  --unhealthy-threshold-count 2 \
  --query 'TargetGroups[0].TargetGroupArn' \
  --output text)

echo "Target Group ARN: $TG_ARN"
```

Example result:

```text
arn:aws:elasticloadbalancing:us-east-1:203637464233:targetgroup/web-servers-tg/1cc16a8fa31b7108
```

---

## 4.2 Register the EC2 Instances

```bash
aws elbv2 register-targets \
  --target-group-arn "$TG_ARN" \
  --targets \
    "Id=$INSTANCE_1" \
    "Id=$INSTANCE_2" \
    "Id=$INSTANCE_3"
```

Wait for the health checks:

```bash
sleep 30
```

Check target health:

```bash
aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN"
```

A concise health-status command is:

```bash
aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN" \
  --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State,TargetHealth.Reason]' \
  --output table
```

---

# Part 5: Create the Application Load Balancer

The Application Load Balancer must use at least two public subnets in different Availability Zones.

```bash
ALB_ARN=$(aws elbv2 create-load-balancer \
  --name web-alb \
  --subnets "$PUBLIC_SUBNET_1" "$PUBLIC_SUBNET_2" \
  --security-groups "$ALB_SG" \
  --scheme internet-facing \
  --type application \
  --query 'LoadBalancers[0].LoadBalancerArn' \
  --output text)

echo "ALB ARN: $ALB_ARN"
```

Wait until the load balancer is available:

```bash
aws elbv2 wait load-balancer-available \
  --load-balancer-arns "$ALB_ARN"
```

Retrieve the ALB DNS name:

```bash
ALB_DNS=$(aws elbv2 describe-load-balancers \
  --load-balancer-arns "$ALB_ARN" \
  --query 'LoadBalancers[0].DNSName' \
  --output text)

echo "ALB DNS: $ALB_DNS"
```

Example results:

```text
ALB ARN: arn:aws:elasticloadbalancing:us-east-1:203637464233:loadbalancer/app/web-alb/af75669d31f5e0a2
ALB DNS: web-alb-1575151601.us-east-1.elb.amazonaws.com
```

---

# Part 6: Create the Listener

The listener accepts HTTP traffic on port `80` and forwards it to the target group.

```bash
LISTENER_ARN=$(aws elbv2 create-listener \
  --load-balancer-arn "$ALB_ARN" \
  --protocol HTTP \
  --port 80 \
  --default-actions "Type=forward,TargetGroupArn=$TG_ARN" \
  --query 'Listeners[0].ListenerArn' \
  --output text)

echo "Listener ARN: $LISTENER_ARN"
```

---

# Part 7: Test the Load Balancer

## Test 1: Basic Connectivity

Test the main page:

```bash
curl "http://$ALB_DNS"
```

Check only the HTTP status code:

```bash
curl -s -o /dev/null -w "%{http_code}\n" "http://$ALB_DNS"
```

Expected result:

```text
200
```

---

## Test 2: Health-Check Endpoint

```bash
curl "http://$ALB_DNS/health"
```

Expected JSON format:

```json
{
  "status": "healthy",
  "instance": "i-xxxxxxxxxxxxxxxxx",
  "az": "us-east-1a",
  "uptime": 123.45
}
```

Example compact response:

```json
{"status":"healthy","instance":"i-07ed4b4d4ff7386bc","az":"us-east-1a","uptime":123.45}
```

---

## Test 3: Load Distribution

Make 20 requests and extract the Instance ID from the `/health` JSON response:

```bash
for i in {1..20}; do
  curl -s "http://$ALB_DNS/health"
  echo
done
```

When `jq` is installed, use:

```bash
for i in {1..20}; do
  curl -s "http://$ALB_DNS/health" | jq -r '.instance'
done | sort | uniq -c
```

Without `jq`, use:

```bash
for i in {1..20}; do
  curl -s "http://$ALB_DNS/health" \
    | sed -n 's/.*"instance":"\([^"]*\)".*/\1/p'
done | sort | uniq -c
```

Example result:

```text
6 i-07ed4b4d4ff7386bc
7 i-09c385136d6ddfb36
7 i-0a8fc9be38be6fa67
```

The exact numbers may differ because ALB distribution is not guaranteed to be perfectly equal over a small number of requests.

---

## Test 4: Simulate an Instance Failure

Stop Instance 1:

```bash
aws ec2 stop-instances \
  --instance-ids "$INSTANCE_1"
```

Wait until it is stopped:

```bash
aws ec2 wait instance-stopped \
  --instance-ids "$INSTANCE_1"
```

Wait for the target group to update:

```bash
sleep 30
```

Check target health:

```bash
aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN" \
  --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State,TargetHealth.Reason]' \
  --output table
```

The stopped instance may appear as:

```text
unused    Target.InvalidState
```

This is expected because a stopped EC2 instance cannot receive traffic.

The two running instances should remain healthy.

Test load distribution again:

```bash
for i in {1..10}; do
  curl -s "http://$ALB_DNS/health" \
    | sed -n 's/.*"instance":"\([^"]*\)".*/\1/p'
done | sort | uniq -c
```

Example result:

```text
5 i-07ed4b4d4ff7386bc
5 i-09c385136d6ddfb36
```

Only the two healthy instances should receive requests.

---

## Test 5: Restore the Stopped Instance

Restart Instance 1:

```bash
aws ec2 start-instances \
  --instance-ids "$INSTANCE_1"
```

Wait until it is running:

```bash
aws ec2 wait instance-running \
  --instance-ids "$INSTANCE_1"
```

Allow time for user services and health checks:

```bash
sleep 60
```

Check the target health again:

```bash
aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN" \
  --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State,TargetHealth.Reason]' \
  --output table
```

Expected final state:

```text
healthy
healthy
healthy
```

If the restarted instance remains unhealthy, inspect its application log:

```bash
sudo cat /home/ec2-user/server.log
```

Also test the local endpoint from inside the instance:

```bash
curl http://localhost/health
```

---

# Troubleshooting Notes

## Problem 1: Multiline AWS CLI Commands Failed

Incorrect:

```bash
aws elbv2 create-target-group
  --name web-servers-tg
```

Bash treats each new line as a separate command unless the previous line ends with `\`.

Correct:

```bash
aws elbv2 create-target-group \
  --name web-servers-tg \
  --protocol HTTP
```

---

## Problem 2: `instance` and `az` Returned `unknown`

The original metadata requests used IMDSv1-style calls:

```bash
curl http://169.254.169.254/latest/meta-data/instance-id
```

The EC2 instances were configured with:

```text
HttpTokens: required
```

This means IMDSv2 was required.

The corrected user-data script first requests a token and then uses that token when reading metadata.

---

## Problem 3: Stopped Instance Appeared as `unused`

After an EC2 instance is stopped, the target group can report:

```text
State: unused
Reason: Target.InvalidState
Description: Target is in the stopped state
```

This is normal. The load balancer sends traffic only to healthy, running targets.

---

## Problem 4: Shell Displayed `[1]+ Stopped`

Messages such as:

```text
[1]+ Stopped
```

are shell job-control messages. They normally appear when a process is suspended, often after pressing `Ctrl+Z`.

To list suspended jobs:

```bash
jobs
```

To resume the latest job in the foreground:

```bash
fg
```

To terminate a suspended job:

```bash
kill %1
```

These shell job messages are separate from the AWS resource state.

---

# Reflection Questions

## 1. How does the load balancer know whether an instance is healthy?

The load balancer periodically sends an HTTP request to the configured health-check path:

```text
/health
```

If the target returns a successful response, normally an HTTP status code between `200` and `399`, for the required number of consecutive checks, the target is marked healthy.

In this lab:

```text
Health-check interval: 10 seconds
Health-check timeout: 5 seconds
Healthy threshold: 2
Unhealthy threshold: 2
```

---

## 2. What happens when an instance fails a health check?

When an instance fails the configured number of consecutive health checks, the target group marks it unhealthy.

The Application Load Balancer stops forwarding new requests to that target and continues sending traffic to the remaining healthy instances.

When the failed instance recovers and passes the healthy threshold, it is automatically returned to service.

---

## 3. Why deploy instances across multiple Availability Zones?

Deploying instances across multiple Availability Zones improves:

- Availability
- Fault tolerance
- Resilience
- Disaster recovery

If one Availability Zone becomes unavailable, the load balancer can continue forwarding traffic to healthy instances in another Availability Zone.

---

## 4. What is the purpose of the `/health` endpoint?

The `/health` endpoint provides a simple way for the load balancer to verify that the application is running and able to respond.

A good health endpoint should:

- Return quickly
- Return HTTP `200` when healthy
- Avoid expensive operations
- Report application status clearly
- Optionally verify critical dependencies

In this lab, it also returns the Instance ID, Availability Zone, and process uptime.

---

## 5. How would sticky sessions be implemented, and when are they needed?

Sticky sessions can be enabled on the target group by configuring load-balancer-generated cookies.

Example:

```bash
aws elbv2 modify-target-group-attributes \
  --target-group-arn "$TG_ARN" \
  --attributes \
    Key=stickiness.enabled,Value=true \
    Key=stickiness.type,Value=lb_cookie \
    Key=stickiness.lb_cookie.duration_seconds,Value=300
```

Sticky sessions are useful when an application stores user session data locally on a specific server.

However, a more scalable design stores session data in a shared service such as:

- Amazon ElastiCache
- Amazon RDS
- DynamoDB
- Another shared session store

This allows any healthy server to process the next request without depending on stickiness.

---

# Final Result

The lab successfully demonstrated:

- Secure traffic flow from the internet to the ALB
- Restricted traffic from the ALB to the EC2 instances
- Target registration
- Application health checks
- Load distribution across three EC2 instances
- Automatic removal of failed or stopped targets
- Automatic recovery after an instance becomes healthy again
- Retrieval of EC2 metadata using IMDSv2

---

# Repository Structure

```
ce-lab-load-balancer/
├── README.md
├── app/
│   ├── server.js
│   └── index.html
├── config/
│   ├── alb-config.txt
│   ├── target-group-config.txt
│   ├── health-check-config.txt
│   └── listener-rules.txt
├── tests/
│   ├── load-distribution-test.md
│   ├── health-check-test.md
│   └── test-commands.sh
└── screenshots/
    ├── alb-dashboard.png
    ├── healthy-targets.png
    ├── unhealthy-target.png
    ├── browser-responses.png
    └── cloudwatch-metrics.png
```

# Load Balancer Architecture

```
Internet
    |
Application Load Balancer (Public Subnets / 2 AZs)
    |
Target Group (HTTP:80, Health Check: /health)
    |
+----------------+----------------+----------------+
| EC2 Instance 1 | EC2 Instance 2 | EC2 Instance 3 |
| AZ-1           | AZ-1           | AZ-2           |
+----------------+----------------+----------------+
```

# Health Check Configuration and Rationale

- Protocol: HTTP
- Path: `/health`
- Interval: 10 seconds
- Timeout: 5 seconds
- Healthy threshold: 2
- Unhealthy threshold: 2

The `/health` endpoint returns HTTP 200 only when the application is healthy, allowing the ALB to automatically remove unhealthy instances and restore them after recovery.

# Testing Methodology and Results

| Test               | Expected Result                               | Outcome |
| ------------------ | --------------------------------------------- | ------- |
| Basic connectivity | HTTP 200                                      | Passed  |
| Load distribution  | Requests distributed across 3 instances       | Passed  |
| Health endpoint    | JSON response from`/health`                 | Passed  |
| Instance failure   | Failed instance removed from rotation         | Passed  |
| Instance recovery  | Instance returned after passing health checks | Passed  |

# Failover Scenario

1. Stop one EC2 instance.
2. Wait for health checks to fail.
3. Verify the target becomes unhealthy.
4. Confirm traffic reaches only healthy instances.
5. Restart the failed instance.
6. Verify it becomes healthy and receives traffic again.

# Best Practices Learned

- Deploy ALBs across multiple Availability Zones.
- Use dedicated health endpoints.
- Restrict EC2 access to ALB security groups only.
- Monitor target health using CloudWatch.
- Configure deregistration delay (connection draining) for graceful shutdowns.
- Consider Auto Scaling and HTTPS with ACM for production workloads.

# Bonus Features

Potential production enhancements:

- HTTPS listener using ACM certificate
- Path-based routing
- Connection draining (deregistration delay)
- CloudWatch alarms
- Auto Scaling Group integration
