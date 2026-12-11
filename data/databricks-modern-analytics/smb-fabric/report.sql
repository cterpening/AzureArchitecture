SELECT channel, SUM(order_count) AS orders, SUM(net_cents) AS net_cents
FROM reporting.daily_channel_sales
GROUP BY channel
ORDER BY channel
