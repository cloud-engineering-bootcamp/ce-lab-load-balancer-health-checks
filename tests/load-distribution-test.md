# Load Distribution Test

Command:

```bash
for i in {1..20}; do
curl -s http://ALB-DNS | grep Instance
done
