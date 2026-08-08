# Test 1: basic Connectivity 

# Wait for ALB to be active
sleep 60

# Test ALB endpoint
curl http://$ALB_DNS

# Should see response from one of the instances

    <!DOCTYPE html>
    <html>
    <head>
      <title>Load Balanced App</title>
      <style>
        body { font-family: Arial; text-align: center; padding: 50px; background: #f0f0f0; }
        .container { background: white; padding: 40px; border-radius: 10px; box-shadow: 0 2px 10px rgba(0,0,0,0.1); }
        .instance { color: #007bff; font-size: 24px; font-weight: bold; }
        .az { color: #28a745; font-size: 18px; }
      </style>
    </head>
    <body>
      <div class="container">
        <h1>🚀 Cloud Engineering Bootcamp</h1>
        <h2>Load Balanced Application</h2>
        <p class="instance">Instance: unknown</p>
        <p class="az">Availability Zone: unknown</p>
        <p>Hostname: ip-10-0-12-52.ec2.internal</p>
        <p>Request count handled: 179</p>
      </div>
    </body>
    </html>


########################################################
#Test 2: Load Distribution

# Make 20 requests and see distribution
for i in {1..20}; do
  curl -s http://$ALB_DNS | grep "Instance:" | sed 's/.*Instance: //'
done | sort | uniq -c

# Expected output:
#   7 i-abc123
#   6 i-def456
#   7 i-ghi789
# (Roughly even distribution)


######################################################################
# Test 3: Health Check Endpoint 
curl http://$ALB_DNS/health

# Should return JSON:
# {"status":"healthy","instance":"i-xxxxx","az":"us-east-1a","uptime":123}

#########################################################
# Test 4: Simulate Instance Failure
# Stop one instance
aws ec2 stop-instances --instance-ids $INSTANCE_1

# Wait 30 seconds for health check to mark unhealthy
sleep 30

# Check target health
aws elbv2 describe-target-health --target-group-arn $TG_ARN
# Should show instance 1 as unhealthy

# Test load distribution (should only use 2 instances now)
for i in {1..10}; do
  curl -s http://$ALB_DNS | grep "Instance:" | sed 's/.*Instance: //'
done | sort | uniq -c

# Expected: Only 2 instances receive traffic


#########################################################
# Test 5: Verify Failover 

# Restart stopped instance
aws ec2 start-instances --instance-ids $INSTANCE_1

# Wait for health check to mark healthy again
sleep 60

# Verify all 3 instances back in rotation
aws elbv2 describe-target-health --target-group-arn $TG_ARN





