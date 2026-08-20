# SaaS Vending Machine - Sample Inputs & Use Cases

This document provides practical sample inputs and use cases for demonstrating and testing the SaaS Vending Machine platform. These examples are designed for presentations, demos, and real-world testing scenarios.

---

## Table of Contents

1. [Use Case 1: Fintech Startup (Premium Tier)](#use-case-1-fintech-startup-premium-tier)
2. [Use Case 2: E-commerce Platform (Standard Tier)](#use-case-2-e-commerce-platform-standard-tier)
3. [Use Case 3: Healthcare SaaS (Premium with Compliance)](#use-case-3-healthcare-saas-premium-with-compliance)
4. [Use Case 4: Educational Institution (Basic Tier)](#use-case-4-educational-institution-basic-tier)
5. [Use Case 5: Multi-Region Enterprise (Global Deployment)](#use-case-5-multi-region-enterprise-global-deployment)

---

## Use Case 1: Fintech Startup (Premium Tier)

### Scenario
A fintech startup named "FinEdge" needs a high-performance, secure infrastructure for their payment processing platform. They require dedicated resources, Redis caching, and compliance features.

### Sample Commands

```bash
# Create the tenant with premium tier
./start.sh create --name "finedge" \
  --environment prod \
  --tier premium \
  --region us-east-1

# Or using the script directly
./scripts/create-tenant.sh --name "finedge" \
  --environment prod \
  --tier premium \
  --region us-east-1
```

### Expected Resources
- **Tier**: Premium
- **Database**: db.r5.xlarge with 500GB storage
- **Cache**: ElastiCache Redis cluster (2 nodes)
- **S3**: Intelligent tiering + Object Lock enabled
- **ALB**: Dedicated Application Load Balancer
- **Replicas**: 3-50 (auto-scaling)

### Sample Test Commands

```bash
# Verify tenant was created
./start.sh list --details --environment prod

# Check specific tenant
kubectl get all -n finedge

# Verify database connection
aws rds describe-db-instances \
  --query 'DBInstances[?DBInstanceIdentifier==`tenant-finedge-db`]'

# Check S3 bucket
aws s3 ls s3://saas-tenant-finedge-* --recursive | head -20
```

### Expected Output
```
Tenant: finedge
├── VPC: vpc-0abc123def456 (10.245.67.0/24)
├── Database: tenant-finedge-db.cluster-xxx.us-east-1.rds.amazonaws.com
├── Cache: finedge-cache.xxx.cache.amazonaws.com:6379
├── S3: saas-tenant-finedge-xxx-yyyy
├── IAM Role: tenant-finedge-app-role
├── Namespace: finedge
└── URLs:
    ├── App: https://finedge.saas-platform.example.com
    └── API: https://api-finedge.saas-platform.example.com
```

---

## Use Case 2: E-commerce Platform (Standard Tier)

### Scenario
An e-commerce company "ShopVibe" needs a scalable platform for their online store. They expect moderate traffic with occasional spikes during sales events.

### Sample Commands

```bash
# Create in staging first for testing
./start.sh create --name "shopvibe" \
  --environment staging \
  --tier standard \
  --region us-west-2

# Promote to production after testing
./start.sh create --name "shopvibe" \
  --environment prod \
  --tier standard \
  --region us-west-2
```

### Dry Run for Cost Estimation

```bash
# Preview changes without applying
./start.sh create --name "shopvibe" \
  --environment prod \
  --tier standard \
  --dry-run
```

### Sample Load Test Commands

```bash
# After deployment, run load tests
kubectl run load-test -n shopvibe --image=williamyeh/wrk \
  -- -t4 -c100 -d30s https://shopvibe.saas-platform.example.com/health

# Monitor scaling
kubectl get hpa -n shopvibe --watch
```

### Expected Configuration
- **Database**: db.t3.medium with 100GB storage
- **Cache**: None (can be enabled later)
- **Replicas**: 2-10 (auto-scaling)
- **CPU**: 4 cores request / 8 cores limit
- **Memory**: 8Gi request / 16Gi limit

---

## Use Case 3: Healthcare SaaS (Premium with Compliance)

### Scenario
A healthcare analytics company "MedSecure" needs HIPAA-compliant infrastructure with encryption, audit logging, and data retention policies.

### Sample Commands

```bash
# Create with compliance features
./start.sh create --name "medsecure" \
  --environment prod \
  --tier premium \
  --region us-east-1

# The compliance settings are automatically applied for premium tier:
# - KMS encryption
# - S3 Object Lock
# - VPC Flow Logs
# - Enhanced monitoring
```

### Verification Commands for Compliance

```bash
# Check encryption at rest
aws kms describe-key --key-id alias/tenant-medsecure

# Verify Object Lock on S3
aws s3api get-object-lock-configuration \
  --bucket saas-tenant-medsecure-xxx

# Check VPC Flow Logs
aws logs describe-log-groups \
  --log-group-name-prefix /aws/vpc/tenant-medsecure

# Verify audit tables in database
kubectl exec -it deployment/medsecure-app -n medsecure -- \
  psql -c "\dt" tenant_medsecure_db
```

### Data Retention Policy Setup

```bash
# After creation, configure additional retention
aws s3api put-bucket-lifecycle-configuration \
  --bucket saas-tenant-medsecure-xxx \
  --lifecycle-configuration file://healthcare-lifecycle.json
```

### Expected Security Features
- ✅ KMS encryption for data at rest
- ✅ TLS encryption in transit
- ✅ VPC Flow Logs enabled
- ✅ S3 Object Lock (compliance mode)
- ✅ 30-day backup retention
- ✅ Audit logging tables

---

## Use Case 4: Educational Institution (Basic Tier)

### Scenario
A university department needs a simple, cost-effective platform for student projects with minimal resource requirements.

### Sample Commands

```bash
# Create basic tier tenant (most cost-effective)
./start.sh create --name "studentlab" \
  --environment dev \
  --tier basic \
  --region us-east-1
```

### Budget-Conscious Testing

```bash
# Check estimated costs (dry run)
./scripts/create-tenant.sh --name "studentlab" \
  --tier basic \
  --dry-run

# Verify resource limits
kubectl describe resourcequota studentlab-quota -n studentlab

# Check actual usage
kubectl top pods -n studentlab
```

### Sample Student Application Deployment

```bash
# Students can deploy their apps within the namespace
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: student-project
  namespace: studentlab
spec:
  replicas: 1
  selector:
    matchLabels:
      app: student-project
  template:
    metadata:
      labels:
        app: student-project
    spec:
      containers:
      - name: app
        image: student/my-project:latest
        resources:
          requests:
            memory: "64Mi"
            cpu: "100m"
          limits:
            memory: "128Mi"
            cpu: "500m"
EOF
```

### Expected Configuration
- **Database**: db.t3.micro with 20GB storage
- **Cache**: Not included
- **Replicas**: 1-3 (auto-scaling)
- **CPU**: 1 core request / 2 cores limit
- **Memory**: 2Gi request / 4Gi limit
- **Max Pods**: 10
- **Cost**: ~$30-50/month

---

## Use Case 5: Multi-Region Enterprise (Global Deployment)

### Scenario
A global enterprise "TechGlobal" needs to deploy the same tenant across multiple regions for high availability and data residency compliance.

### Sample Commands

```bash
# Primary deployment in US
./start.sh create --name "techglobal" \
  --environment prod \
  --tier premium \
  --region us-east-1

# Secondary deployment in EU (for GDPR compliance)
./start.sh create --name "techglobal-eu" \
  --environment prod \
  --tier premium \
  --region eu-west-1

# Asia-Pacific deployment
./start.sh create --name "techglobal-apac" \
  --environment prod \
  --tier premium \
  --region ap-southeast-1
```

### Cross-Region Validation

```bash
# List all TechGlobal deployments
./start.sh list --format table | grep techglobal

# Verify each region
for region in us-east-1 eu-west-1 ap-southeast-1; do
  echo "=== Checking $region ==="
  aws eks update-kubeconfig --region $region --name saas-cluster-prod
  kubectl get pods -n techglobal 2>/dev/null || \
    kubectl get pods -n techglobal-${region//-/_}
done
```

### Global DNS Configuration

```bash
# Configure Route53 for geo-routing
aws route53 change-resource-record-sets \
  --hosted-zone-id ZXXXXXXXXXXXXX \
  --change-batch file://georouting.json
```

### Disaster Recovery Test

```bash
# Simulate region failure - migrate tenant to backup region
./scripts/delete-tenant.sh --name "techglobal" \
  --environment prod \
  --region us-east-1 \
  --force

# Verify automatic failover (if configured)
curl -I https://techglobal.saas-platform.example.com
# Should route to EU region
```

---

## Quick Reference: Sample Tenant Names

For testing, use these sample tenant names:

| Tenant Name | Tier | Environment | Use Case |
|-------------|------|-------------|----------|
| `finedge` | premium | prod | Fintech payments |
| `shopvibe` | standard | prod | E-commerce |
| `medsecure` | premium | prod | Healthcare/HIPAA |
| `studentlab` | basic | dev | Educational |
| `techglobal` | premium | prod | Multi-region enterprise |
| `cloudsync` | standard | prod | Data sync platform |
| `retailpro` | standard | staging | Retail management |
| `startupx` | basic | dev | Startup MVP |
| `enterpriseco` | premium | prod | Large enterprise |
| `govcloud` | premium | prod | Government sector |

---

## Testing Checklist

After creating each tenant, verify:

- [ ] Terraform apply completed successfully
- [ ] VPC created with correct CIDR
- [ ] RDS database is accessible
- [ ] S3 bucket has proper encryption
- [ ] Kubernetes namespace created
- [ ] Resource quotas applied correctly
- [ ] IAM roles configured with IRSA
- [ ] Network policies are in place
- [ ] Application responds on expected URL
- [ ] Auto-scaling (HPA) is configured
- [ ] Monitoring and logging enabled
- [ ] Database seeded with initial schema
- [ ] Secrets stored securely

---

## Common Test Scenarios

### Scenario A: Load Testing

```bash
# Create tenant
./start.sh create --name "loadtest" --tier standard

# Generate load
kubectl run -n loadtest --rm -i --tty load-generator \
  --image=busybox:1.28 --restart=Never -- \
  /bin/sh -c "while true; do wget -q -O- http://loadtest-service/load; done"

# Monitor in another terminal
kubectl get hpa -n loadtest --watch
```

### Scenario B: Backup and Recovery

```bash
# Create tenant with data
./start.sh create --name "backupdemo" --tier standard

# Add some data
echo "INSERT INTO users (email) VALUES ('test@example.com');" | \
  kubectl exec -i -n backupdemo deployment/backupdemo-app -- psql

# Delete with backup
./start.sh delete --name "backupdemo" --force

# Verify backup exists
ls -la backups/backupdemo-*
```

### Scenario C: Multi-tenant Isolation Verification

```bash
# Create two tenants
./start.sh create --name "tenantA" --tier basic
./start.sh create --name "tenantB" --tier basic

# Verify network isolation
kubectl get networkpolicy -n tenantA
kubectl get networkpolicy -n tenantB

# Attempt cross-tenant access (should fail)
kubectl exec -it -n tenantA deployment/tenantA-app -- \
  curl tenantB-service.tenantB.svc.cluster.local
```

---

## Troubleshooting Sample Commands

```bash
# Check tenant status
./start.sh list --details --name "finedge"

# View Terraform state
terraform -chdir=terraform/environments/prod show

# Check Kubernetes events
kubectl get events -n finedge --sort-by='.lastTimestamp'

# View application logs
kubectl logs -n finedge -l app=finedge-app --tail=100

# Check database connectivity
kubectl exec -it -n finedge deployment/finedge-app -- \
  psql -h $DB_HOST -U tenant_finedge_user -d tenant_finedge_db

# Verify S3 access
kubectl exec -it -n finedge deployment/finedge-app -- \
  aws s3 ls s3://saas-tenant-finedge-*/

# Check IAM role permissions
aws sts assume-role \
  --role-arn arn:aws:iam::ACCOUNT:role/tenant-finedge-app-role \
  --role-session-name test
```

---

## Presentation Tips

### Demo Flow

1. **Start with status check**
   ```bash
   ./start.sh status
   ```

2. **Create tenant (premium tier for wow factor)**
   ```bash
   ./start.sh create --name "demo-premium" --tier premium --environment prod
   ```

3. **Show real-time progress**
   ```bash
   # In another terminal
   watch -n 2 'kubectl get pods -n demo-premium'
   ```

4. **Verify resources**
   ```bash
   ./start.sh list --details --name "demo-premium"
   ```

5. **Show multi-tenancy**
   ```bash
   ./start.sh create --name "demo-basic" --tier basic --environment dev
   ```

6. **Compare tiers**
   ```bash
   ./start.sh list --format table
   ```

7. **Clean up**
   ```bash
   ./start.sh delete --name "demo-premium" --force
   ./start.sh delete --name "demo-basic" --force
   ```

---

**Note**: These samples assume AWS credentials are configured and EKS clusters are pre-created. See the main README.md for setup instructions.
