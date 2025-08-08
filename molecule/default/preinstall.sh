#!/bin/bash
# Create a fake systemctl command to prevent systemd-related failures
cat > /usr/bin/systemctl << 'EOF'
#!/bin/bash
case "$1" in
  start|stop|restart|reload|status|enable|disable|mask|unmask)
    exit 0
    ;;
  *)
    echo "Running systemctl $@"
    exit 0
    ;;
esac
EOF
chmod +x /usr/bin/systemctl
