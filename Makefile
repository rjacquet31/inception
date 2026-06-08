NAME    := inception
COMPOSE := docker compose -f srcs/docker-compose.yml -p $(NAME)

all: up

up:
	@mkdir -p /home/rjacquet/data/mariadb /home/rjacquet/data/wordpress
	$(COMPOSE) up -d --build

down:
	$(COMPOSE) down

stop:
	$(COMPOSE) stop

start:
	$(COMPOSE) start

logs:
	$(COMPOSE) logs -f

ps:
	$(COMPOSE) ps

clean: down
	docker system prune -af

fclean: clean
	@docker volume rm mariadb wordpress 2>/dev/null || true
	@sudo rm -rf /home/rjacquet/data/mariadb/* /home/rjacquet/data/wordpress/*

re: fclean all

.PHONY: all up down stop start logs ps clean fclean re
