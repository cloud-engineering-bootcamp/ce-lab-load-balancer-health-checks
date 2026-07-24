
That's a good decision. Since this is a lab, it's often better **not to modify the provided files** unless the lab explicitly asks you to. Instead, you can document the issue and understand why it happened.

---

# Lab Note: Why does the page show `Instance: unknown`?

## Problem

The web application displayed:

```text
Instance: unknown
Availability Zone: unknown
```

instead of showing the EC2 Instance ID and Availability Zone.

However, the load balancer still distributed traffic correctly, as confirmed by different hostnames.

---

## Evidence

### 1. Target health

```bash
aws elbv2 describe-target-health \
  --target-group-arn "$TG_ARN"
```

Output:

```text
Healthy:
i-068b1fe0ff10842c8
i-019b85270f2ea5b3e

Unhealthy:
i-06a46eee5a7e17527
```

This proves the Application Load Balancer and Target Group were functioning correctly.

---

### 2. Load balancing works

```bash
for i in {1..20}; do
  curl -s "http://$ALB_DNS" |
    sed -n 's/.*Hostname: \([^<]*\).*/\1/p'
done | sort | uniq -c
```

Example output:

```text
11 ip-10-0-1-112.ec2.internal
9  ip-10-0-12-52.ec2.internal
```

This confirms that requests were distributed between the two healthy EC2 instances.

---

### 3. Web page output

```html
Instance: unknown
Availability Zone: unknown
Hostname: ip-10-0-1-112.ec2.internal
```

The hostname changes, but the instance ID and Availability Zone remain `unknown`.

---

## Root Cause

The lab's `userdata.sh` retrieves EC2 metadata using **Instance Metadata Service Version 1 (IMDSv1)**:

```bash
INSTANCE_ID=$(curl -s http://169.254.169.254/latest/meta-data/instance-id)

AZ=$(curl -s http://169.254.169.254/latest/meta-data/placement/availability-zone)
```

The EC2 instances created in this lab are configured to require **Instance Metadata Service Version 2 (IMDSv2)**.

This was verified using:

```bash
aws ec2 describe-instances \
  --instance-ids "$INSTANCE_2" \
  --query 'Reservations[0].Instances[0].MetadataOptions' \
  --output table
```

Output:

```text
HttpTokens: required
```

Since IMDSv2 requires a session token, the metadata requests in `userdata.sh` fail, leaving the environment variables empty.

---

## Effect on the application

The Node.js application contains:

```javascript
const INSTANCE_ID = process.env.INSTANCE_ID || 'unknown';
const AZ = process.env.AZ || 'unknown';
```

Because the environment variables are empty, the application falls back to:

```text
Instance: unknown
Availability Zone: unknown
```

---

## Why load balancing still works

The Application Load Balancer routes traffic based on **target health**, not on the values displayed by the web page.

The hostname is generated independently by Node.js using:

```javascript
os.hostname()
```

Each EC2 instance has a unique hostname, so request distribution can still be observed correctly.

---

## Solution (for future labs)

If modification is allowed, replace the IMDSv1 metadata requests with IMDSv2-compatible requests.

Example:

```bash
TOKEN=$(curl -X PUT \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" \
  http://169.254.169.254/latest/api/token)

INSTANCE_ID=$(curl \
  -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/instance-id)
```

---

# Key Takeaways

* The Application Load Balancer, Target Group, Listener, and Health Checks worked correctly.
* Traffic was distributed only to healthy targets.
* The displayed `unknown` values were caused by an incompatibility between the lab's `userdata.sh` (written for IMDSv1) and EC2 instances configured to require IMDSv2.
* This issue affects only the displayed metadata, **not** the operation of the load balancer or target group.
