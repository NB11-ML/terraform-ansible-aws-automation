output "provisioned_servers" {
    description = "Details of EC2 instances created via for each"
    value = {
        for key, instance in aws_instance.servers : key => {
            id = instance.id
            public_ip = instance.public_ip
            environment = instance.tags["Environment"]
            role = instance.tags["Role"]
        }
    }
}