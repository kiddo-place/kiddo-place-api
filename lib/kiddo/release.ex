defmodule Kiddo.Release do
  @app :kiddo

  # add migrate pre-start command to migrate the DB on sliplane.
  # Sliplane has no predeploy command, which wouldn't help either way because
  # the docker image doesn't contain mix.
  # In the future, the DB migration may run on CI.
  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} =
        Ecto.Migrator.with_repo(repo, fn repo ->
          Ecto.Migrator.run(repo, Ecto.Migrator.migrations_path(repo), :up, all: true)
        end)
    end
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end
end
