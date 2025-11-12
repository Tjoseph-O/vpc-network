.PHONY: install uninstall clean test

install:
	@echo "Installing vpcctl..."
	chmod +x vpcctl
	sudo cp vpcctl /usr/local/bin/
	sudo mkdir -p /var/lib/vpcctl
	@echo "Installation complete. Run 'vpcctl --help' to get started."

uninstall:
	@echo "Uninstalling vpcctl..."
	sudo rm -f /usr/local/bin/vpcctl
	sudo rm -rf /var/lib/vpcctl
	@echo "Uninstallation complete."

clean:
	@echo "Cleaning up all VPC resources..."
	./cleanup.sh

test:
	@echo "Running tests..."
	cd tests && ./test_basic.sh
