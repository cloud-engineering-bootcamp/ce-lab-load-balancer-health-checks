hxxx@xx-:~/Ironhack/Week3/LM3_03/ce-lab-load-balancer-health-checks$ # Make 20 requests and see distributionn

for i in {1..20}; do

  curl -s http://$ALB_DNS | grep "Instance:" | sed 's/.*Instance: //'

done | sort | uniq -c



# Expected output:


# (Roughly even distribution)

    6 i-07ed4b4d4ff7386bc</p>

    7 i-09c385136d6ddfb36</p>

    7 i-0a8fc9be38be6fa67
