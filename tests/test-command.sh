#!/bin/bash

echo "Testing ALB"

curl http://$ALB_DNS


echo "Testing health endpoint"

curl http://$ALB_DNS/health


echo "Load distribution"

for i in {1..20}
do
curl -s http://$ALB_DNS | grep Instance
done