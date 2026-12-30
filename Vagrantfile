Vagrant.configure("2") do |config|
  config.vm.box = "bento/ubuntu-22.04"
  config.vm.hostname = "devops"
  config.vm.boot_timeout = 600
  config.vm.network "private_network", ip: "192.168.33.10"

  config.vm.provider "virtualbox" do |vb|
    vb.name = "devops-projet"
    vb.cpus = ENV.fetch("VM_CPUS", "4").to_i
    vb.memory = ENV.fetch("VM_RAM", "8192").to_i
  end

  config.vm.provider "vmware_desktop" do |vmware|
    vmware.gui = false
    vmware.vmx["numvcpus"] = ENV.fetch("VM_CPUS", "4")
    vmware.vmx["mainMem.useNamedFile"] = "FALSE"
    vmware.vmx["memsize"] = ENV.fetch("VM_RAM", "8192")
  end

  config.vm.provision "shell", path: "scripts/install-tools.sh"
end
