# Lab Solution

Target Group ARN: arn:aws:elasticloadbalancing:us-east-1:829910101871:targetgroup/web-servers-tg/0ea1a9afe204cc74

ALB ARN: arn:aws:elasticloadbalancing:us-east-1:829910101871:loadbalancer/app/web-alb/002fae904bc4ab73

ALB DNS: web-alb-1477578087.us-east-1.elb.amazonaws.com

---

## Screenshots

### ALB Dashboard

**Screenshot 1: ALB Dashboard**
![ALB Dashboard](screenshots/01-alb-dashboard.png)

### Target group with healthy targets

**Screenshot 2: Target group with healthy targets**
![Healthy targets](screenshots/02-target-group.png)

### Target group with one unhealthy target

**Screenshot 3: Target group with one unhealthy target**
![Unhealthy target](screenshots/03-target-group-unhealthy.png)

### Browser showing responses from different servers

**Screenshot 4: Browser**
![Browser](screenshots/04-browser-response.png)

---



## Reflection Questions

1. How does the load balancer know if an instance is healthy?

Ans: It performs the healthy checks depending on how it is configured in the target group. 
It checks in a specific protocol for a path. The status can be establish within the application

2. What happens when an instance fails a health check?

Ans: The load balancer will not send requests to it. 

3. Why deploy instances across multiple Availability Zones?

Ans: To have more flexibility in case an instance fails. 

4. What is the purpose of the /health endpoint?

Ans: To provide the load balancer the status of the instance to consider it available for receiving requests.

5. How would you implement sticky sessions? When would you need them?

Ans: When you want to keep the information from the user a bit longer 
(for example, in a payment page, you want to keep the session open for the same user to make UX more comfortable)