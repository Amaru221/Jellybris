using Jellyfin.Plugin.Jellybris;
using Jellyfin.Plugin.Jellybris.Services;
using MediaBrowser.Controller;
using Microsoft.Extensions.DependencyInjection;
using Moq;
using Xunit;

namespace Jellyfin.Plugin.Jellybris.Tests;

public sealed class PluginServiceRegistratorTests
{
    [Fact]
    public void RegisterServices_RegistersPluginInfoServiceAsSingleton()
    {
        var services = new ServiceCollection();
        var host = new Mock<IServerApplicationHost>();
        var registrator = new PluginServiceRegistrator();

        registrator.RegisterServices(services, host.Object);

        var descriptor = Assert.Single(services, d => d.ServiceType == typeof(PluginInfoService));
        Assert.Equal(ServiceLifetime.Singleton, descriptor.Lifetime);

        using var provider = services.BuildServiceProvider();
        var info = provider.GetRequiredService<PluginInfoService>();
        Assert.Equal("Jellybris", info.Name);
        Assert.Equal(Plugin.PluginId, info.Id);
        Assert.Equal(Plugin.PluginVersion, info.Version);
    }
}
