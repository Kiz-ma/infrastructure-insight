Vagrant.configure("2") do |config|

    if Vagrant.has_plugin?("vagrant-vbguest")
        config.vbguest.auto_update = false
    end

    # Place new private ssh key into each VM
    config.ssh.insert_key = true
    config.vm.boot_timeout = 600

    # Global defaults
    config.vm.provider "virtualbox" do |vb|
        vb.memory = 512
        vb.cpus = 1
    end

    config.vm.provision "shell", path: "provision/setup_devops_user.sh"

    # Define the Load Balancer
    config.vm.define "lb01" do |lb|
        lb.vm.hostname = "lb01"
        lb.vm.box = "bento/ubuntu-24.04"
        lb.vm.network "private_network", ip: "192.168.56.10"
        lb.vm.network "forwarded_port", guest: 1194, host: 1194, protocol: "udp"

        lb.vm.provider "virtualbox" do |vb|
            vb.memory = 1024
        end

        lb.vm.provision "shell", path: "provision/setup_lb.sh"
        lb.vm.provision "shell", path: "provision/lockdown_lb.sh"
    end

    # Define the Web Servers
    config.vm.define "web01" do |web|
        web.vm.hostname = "web01"
        web.vm.box = "bento/ubuntu-24.04"
        web.vm.network "private_network", ip: "192.168.56.11"
        web.vm.provision "shell", path: "provision/setup_web.sh"
        web.vm.provision "shell", path: "provision/lockdown.sh"
    end

    config.vm.define "web02" do |web|
        web.vm.hostname = "web02"
        web.vm.box = "bento/ubuntu-24.04"
        web.vm.network "private_network", ip: "192.168.56.12"
        web.vm.provision "shell", path: "provision/setup_web.sh"
        web.vm.provision "shell", path: "provision/lockdown.sh"
    end

    # Define the App Server
    config.vm.define "app01" do |app|
        app.vm.hostname = "app01"
        app.vm.box = "bento/ubuntu-24.04"
        app.vm.network "private_network", ip: "192.168.56.13"
        app.vm.provision "shell", path: "provision/setup_app.sh", run: "always"
        app.vm.provision "shell", path: "provision/lockdown.sh", run: "always"
    end

    # Define the Backup Server
    config.vm.define "backup01" do |backup|
        backup.vm.hostname = "backup01"
        backup.vm.box = "bento/ubuntu-24.04"
        backup.vm.network "private_network", ip: "192.168.56.14"
        backup.vm.provision "shell", path: "provision/setup_backup.sh"
        backup.vm.provision "shell", path: "provision/lockdown.sh"
    end
end