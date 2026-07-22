# Health Check Failover Test

Stopped one EC2 instance.

Observed:

- Target changed from healthy to unhealthy
- ALB removed instance from rotation
- Remaining instances continued serving traffic

After restart:

- Instance became healthy again
- Traffic returned to all instances