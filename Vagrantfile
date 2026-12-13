# -*- mode: ruby -*-
# vi: set ft=ruby :

# WordPress con pila LEMP (Nginx, PHP-FPM y MariaDB) en una sola máquina.
# Todo se instala solo con "vagrant up".

Vagrant.configure("2") do |config|

  # Uso Debian 12, como pide el enunciado
  config.vm.box = "debian/bookworm64"
  config.vm.hostname = "lempAdrianRios"

  # El 8080 de mi portátil va al 80 de la máquina (HTTP)
  # y el 8443 va al 443 (HTTPS)
  config.vm.network "forwarded_port", guest: 80,  host: 8080
  config.vm.network "forwarded_port", guest: 443, host: 8443

  config.vm.provider "virtualbox" do |vb|
    vb.name   = "lempAdrianRios"
    vb.memory = 2048
  end

  # Los scripts se ejecutan en este orden
  config.vm.provision "lemp",           type: "shell", path: "provision/lemp.sh"
  config.vm.provision "wordpress",      type: "shell", path: "provision/wordpress.sh"
  config.vm.provision "https",          type: "shell", path: "provision/https.sh"
  config.vm.provision "wpscan-antes",   type: "shell", path: "provision/wpscan.sh", args: "antes"
  config.vm.provision "seguridad",      type: "shell", path: "provision/seguridad.sh"
  config.vm.provision "wpscan-despues", type: "shell", path: "provision/wpscan.sh", args: "despues"

end
